#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
ENV_FILE="${ENV_FILE:-$PROJECT_ROOT/server/.env}"
OUTPUT_FILE="${OUTPUT_FILE:-/mnt/palworld-data/Saved/Config/LinuxServer/PalWorldSettings.ini}"

if [[ ! -f "$ENV_FILE" ]]; then
    echo "ERRO: arquivo de ambiente não encontrado: $ENV_FILE" >&2
    exit 1
fi

set -a
source "$ENV_FILE"
set +a

: "${SERVER_NAME:?SERVER_NAME não definido}"
: "${SERVER_DESCRIPTION:?SERVER_DESCRIPTION não definido}"
: "${SERVER_PASSWORD:?SERVER_PASSWORD não definido}"
: "${ADMIN_PASSWORD:?ADMIN_PASSWORD não definido}"
: "${SERVER_PLAYER_MAX_NUM:=8}"

: "${PAL_SPAWN_NUM_RATE:=1.5}"
: "${PAL_DAMAGE_RATE_ATTACK:=1.2}"
: "${PAL_DAMAGE_RATE_DEFENSE:=1.0}"
: "${ENEMY_DROP_ITEM_RATE:=2.0}"
: "${COLLECTION_DROP_RATE:=2.0}"

if [[ "$SERVER_PASSWORD" == "CHANGE_ME" || "$ADMIN_PASSWORD" == "CHANGE_ME" ]]; then
    echo "ERRO: configure as senhas reais antes de gerar o arquivo." >&2
    exit 1
fi

if ! [[ "$SERVER_PLAYER_MAX_NUM" =~ ^[1-9][0-9]*$ ]] || (( SERVER_PLAYER_MAX_NUM > 32 )); then
    echo "ERRO: SERVER_PLAYER_MAX_NUM deve ser um inteiro entre 1 e 32." >&2
    exit 1
fi

export SERVER_NAME SERVER_DESCRIPTION SERVER_PASSWORD ADMIN_PASSWORD SERVER_PLAYER_MAX_NUM
export PAL_SPAWN_NUM_RATE PAL_DAMAGE_RATE_ATTACK PAL_DAMAGE_RATE_DEFENSE
export ENEMY_DROP_ITEM_RATE COLLECTION_DROP_RATE
export OUTPUT_FILE

python3 <<'PY'
import os
import tempfile
from pathlib import Path

def ini_escape(value):
    if "\n" in value or "\r" in value:
        raise ValueError("Valores não podem conter quebras de linha.")
    return value.replace("\\", "\\\\").replace('"', '\\"')

settings = {
    "ServerName": os.environ["SERVER_NAME"],
    "ServerDescription": os.environ["SERVER_DESCRIPTION"],
    "ServerPassword": os.environ["SERVER_PASSWORD"],
    "AdminPassword": os.environ["ADMIN_PASSWORD"],
}

output = Path(os.environ["OUTPUT_FILE"])
output.parent.mkdir(parents=True, exist_ok=True)

multipliers = {
    "PalSpawnNumRate": float(os.environ["PAL_SPAWN_NUM_RATE"]),
    "PalDamageRateAttack": float(os.environ["PAL_DAMAGE_RATE_ATTACK"]),
    "PalDamageRateDefense": float(os.environ["PAL_DAMAGE_RATE_DEFENSE"]),
    "EnemyDropItemRate": float(os.environ["ENEMY_DROP_ITEM_RATE"]),
    "CollectionDropRate": float(os.environ["COLLECTION_DROP_RATE"]),
}

if not all(0 < value < float("inf") for value in multipliers.values()):
    raise ValueError("Multiplicadores devem ser números positivos e finitos.")

content = (
    "[/Script/Pal.PalGameWorldSettings]\n"
    "; Generated automatically. Do not edit manually.\n"
    "OptionSettings=("
    + ",".join(
        f'{key}="{ini_escape(value)}"'
        for key, value in settings.items()
    )
    + f',ServerPlayerMaxNum={int(os.environ["SERVER_PLAYER_MAX_NUM"])}'
    + "," + ",".join(
        f"{key}={value:g}"
        for key, value in multipliers.items()
    )
    + ",RESTAPIEnabled=True,RESTAPIPort=8212,RCONEnabled=False,bIsUseBackupSaveData=True)\n"
)

fd, temporary_path = tempfile.mkstemp(
    prefix=".PalWorldSettings.",
    dir=output.parent,
    text=True,
)

try:
    with os.fdopen(fd, "w", encoding="utf-8") as file:
        file.write(content)
        file.flush()
        os.fsync(file.fileno())

    os.chown(temporary_path, 999, 999)
    os.chmod(temporary_path, 0o600)
    os.replace(temporary_path, output)

finally:
    if os.path.exists(temporary_path):
        os.unlink(temporary_path)

print(f"Configuração gerada com sucesso: {output}")
PY
