import os
import subprocess
import sys
import time
import uuid
from urllib.parse import quote

import google.auth
from google.auth.transport.requests import AuthorizedSession


# Configuration
PROJECT_ID = os.environ.get("GCP_PROJECT_ID")
ZONE = os.environ.get("GCP_ZONE")
INSTANCE_NAME = os.environ.get("VM_INSTANCE_NAME")

REMOTE_WRAPPER = "/usr/local/sbin/palworld-shutdown"

# The shutdown routine includes 15 minutes of warnings,
# followed by graceful shutdown and backup.
SSH_TIMEOUT_SECONDS = 7200

# Compute Engine API polling
OPERATION_TIMEOUT_SECONDS = 300
INSTANCE_TIMEOUT_SECONDS = 300
POLL_INTERVAL_SECONDS = 10

COMPUTE_API = "https://compute.googleapis.com/compute/v1"


def log(message):
    print(f"[palworld-cloud-run] {message}", flush=True)


def fail(message):
    log(f"ERROR: {message}")
    sys.exit(1)


def validate_configuration():
    required = {
        "GCP_PROJECT_ID": PROJECT_ID,
        "GCP_ZONE": ZONE,
        "VM_INSTANCE_NAME": INSTANCE_NAME,
    }

    missing = [
        name for name, value in required.items()
        if not value
    ]

    if missing:
        fail(f"Missing environment variables: {', '.join(missing)}")


def run_remote_shutdown():
    log(f"Connecting to VM {INSTANCE_NAME} through IAP...")

    command = [
        "gcloud",
        "compute",
        "ssh",
        INSTANCE_NAME,
        "--project",
        PROJECT_ID,
        "--zone",
        ZONE,
        "--tunnel-through-iap",
        "--quiet",
        "--ssh-flag=-oServerAliveInterval=30",
        "--ssh-flag=-oServerAliveCountMax=10",
        "--ssh-flag=-oConnectTimeout=30",
        "--command",
        f"sudo -n {REMOTE_WRAPPER}",
    ]

    try:
        result = subprocess.run(
            command,
            capture_output=True,
            text=True,
            timeout=SSH_TIMEOUT_SECONDS,
            check=False,
        )

    except subprocess.TimeoutExpired:
        fail(
            "Remote shutdown exceeded "
            f"{SSH_TIMEOUT_SECONDS} seconds."
        )

    if result.stdout:
        print(result.stdout, flush=True)

    if result.stderr:
        print(result.stderr, file=sys.stderr, flush=True)

    if result.returncode != 0:
        fail(
            "Remote shutdown or backup failed. "
            f"SSH exit code: {result.returncode}. "
            "The VM will NOT be stopped by this Job."
        )

    log("Remote shutdown and backup completed successfully.")


def get_compute_session():
    credentials, _ = google.auth.default(
        scopes=["https://www.googleapis.com/auth/cloud-platform"]
    )

    return AuthorizedSession(credentials)


def get_instance(session):
    url = (
        f"{COMPUTE_API}/projects/{quote(PROJECT_ID, safe='')}"
        f"/zones/{quote(ZONE, safe='')}"
        f"/instances/{quote(INSTANCE_NAME, safe='')}"
    )

    response = session.get(url, timeout=30)
    response.raise_for_status()

    return response.json()


def wait_for_instance_terminated(session):
    log("Waiting for VM to reach TERMINATED state...")

    deadline = time.monotonic() + INSTANCE_TIMEOUT_SECONDS

    while time.monotonic() < deadline:
        instance = get_instance(session)
        status = instance.get("status")

        log(f"Current VM status: {status}")

        if status == "TERMINATED":
            log("VM is TERMINATED.")
            return

        if status not in ("RUNNING", "STOPPING"):
            fail(f"Unexpected VM status: {status}")

        time.sleep(POLL_INTERVAL_SECONDS)

    fail("Timed out waiting for VM termination.")


def stop_instance(session):
    instance = get_instance(session)
    status = instance.get("status")

    log(f"VM status before stop request: {status}")

    if status == "TERMINATED":
        log("VM is already terminated. Nothing to do.")
        return

    if status == "STOPPING":
        log("VM is already stopping.")
        wait_for_instance_terminated(session)
        return

    if status != "RUNNING":
        fail(f"Cannot stop VM in state: {status}")

    url = (
        f"{COMPUTE_API}/projects/{quote(PROJECT_ID, safe='')}"
        f"/zones/{quote(ZONE, safe='')}"
        f"/instances/{quote(INSTANCE_NAME, safe='')}/stop"
    )

    request_id = str(uuid.uuid4())

    log("Requesting Compute Engine VM stop...")

    response = session.post(
        url,
        params={"requestId": request_id},
        timeout=30,
    )
    response.raise_for_status()

    operation = response.json()
    operation_name = operation.get("name")

    if not operation_name:
        fail("Compute Engine did not return an operation name.")

    log(f"Stop operation started: {operation_name}")

    wait_for_operation(session, operation_name)

    wait_for_instance_terminated(session)


def wait_for_operation(session, operation_name):
    log("Waiting for Compute Engine operation...")

    url = (
        f"{COMPUTE_API}/projects/{quote(PROJECT_ID, safe='')}"
        f"/zones/{quote(ZONE, safe='')}"
        f"/operations/{quote(operation_name, safe='')}"
    )

    deadline = time.monotonic() + OPERATION_TIMEOUT_SECONDS

    while time.monotonic() < deadline:
        response = session.get(url, timeout=30)
        response.raise_for_status()

        operation = response.json()

        if operation.get("status") == "DONE":
            error = operation.get("error")

            if error:
                fail(f"Compute Engine stop operation failed: {error}")

            log("Compute Engine stop operation completed.")
            return

        time.sleep(POLL_INTERVAL_SECONDS)

    fail("Timed out waiting for Compute Engine stop operation.")


def main():
    log("Starting Palworld shutdown orchestration.")

    validate_configuration()

    # Check VM state before attempting SSH.
    session = get_compute_session()
    instance = get_instance(session)
    status = instance.get("status")

    log(f"Initial VM status: {status}")

    if status == "TERMINATED":
        log("VM is already terminated. Shutdown workflow completed.")
        return

    if status == "STOPPING":
        log("VM is already stopping. Waiting for termination.")
        wait_for_instance_terminated(session)
        log("Shutdown workflow completed successfully.")
        return

    if status != "RUNNING":
        fail(f"Cannot start shutdown workflow in VM state: {status}")

    # graceful server shutdown and backup.
    run_remote_shutdown()

    # stop VM only after remote success.
    stop_instance(session)

    log("Palworld shutdown workflow completed successfully.")
