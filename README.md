# Palworld GCP Infrastructure

Infraestrutura como código para hospedar e operar um servidor dedicado de **Palworld** no Google Cloud Platform (GCP). O projeto combina Terraform, Compute Engine, Docker, Secret Manager, Cloud Storage, Cloud Run Jobs e Cloud Scheduler.

> **Estado do projeto:** a infraestrutura principal foi provisionada e o container do Palworld foi iniciado com sucesso. Conectividade externa, backup/restore, shutdown automatizado e agendamentos ainda precisam de validação ponta a ponta. Consulte [docs/roadmap.md](docs/roadmap.md) e [docs/operations.md](docs/operations.md).

## Objetivos

- Provisionar a infraestrutura com Terraform.
- Executar o servidor dedicado em uma VM Linux, usando Docker Compose.
- Manter os saves em disco persistente, separado do disco de boot.
- Recuperar configurações sensíveis pelo Secret Manager, sem armazenar `.env` no Git.
- Automatizar start/stop da VM por Cloud Scheduler.
- Encerrar o jogo de forma controlada e realizar backup antes de desligar a VM.
- Evoluir futuramente para uma aplicação administrativa, com API e painel web.

## Arquitetura implantada

```text
                         JOGADORES
                             |
                         UDP 8211
                             |
                    GCP VPC / FIREWALL
                             |
                 +------------------------+
                 | Compute Engine         |
                 | palworld-server        |
                 |                        |
                 | Docker Compose         |
                 |  └─ Palworld Dedicated |
                 |                        |
                 | Disco persistente      |
                 | /mnt/palworld-data     |
                 +------------------------+
                       |            ^
             backup    |            | bootstrap/configuração
                       v            |
              Cloud Storage    Secret Manager
              backups          palworld-server-env

      Cloud Scheduler                 Cloud Scheduler
        start VM                         stop VM
           |                               |
           v                               v
     Compute Engine                 Cloud Run Job
                                    palworld-shutdown
                                           |
                                      IAP / SSH
                                           |
                                      Compute Engine
```

O Cloud Run Job `palworld-shutdown` é um **orquestrador de encerramento**, não o backend administrativo Spring Boot que aparece no roadmap futuro. O start agendado e o stop agendado são operações distintas.

## Recursos GCP

| Recurso | Identificação / configuração |
|---|---|
| Projeto | `palworld-cloud-2026` |
| Região | `southamerica-west1` |
| Zona | `southamerica-west1-a` |
| VPC | `palworld-vpc` |
| Subnet | `palworld-subnet` |
| VM | `palworld-server` |
| Tipo de máquina | `e2-standard-4` |
| Disco de boot | 30 GB |
| Disco de dados | 50 GB |
| Service account da VM | `palworld-server@palworld-cloud-2026.iam.gserviceaccount.com` |
| Secret | `palworld-server-env` |
| Bucket de backups | `palworld-cloud-2026-backups` |
| Bucket de deployment | `palworld-cloud-2026-deployments` |
| Cloud Run Job | `palworld-shutdown` |
| Região do Cloud Run / Scheduler | `southamerica-west1` / `southamerica-east1` |
| Fuso horário dos agendamentos | `America/Sao_Paulo` |

A VM usa a imagem `ghcr.io/pocketpairjp/palserver:v1.0.5.102999`. A porta de jogo publicada é `8211/udp`. A porta `8212/tcp` está vinculada somente a `127.0.0.1`.

## Estrutura do repositório

```text
palworld-gcp-infrastructure-server/
├── infra/
│   └── terraform/
│       ├── modules/
│       │   └── compute/
│       │       └── scripts/
│       │           └── startup-script.sh
│       └── environments/
│           └── production/
├── server/
│   ├── config/
│   │   └── PalWorldSettings.ini.example
│   ├── docker/
│   │   ├── compose.yaml
│   │   └── helper.sh
│   ├── scripts/
│   │   ├── render-config.sh
│   │   ├── restore.sh
│   │   ├── backup.sh
│   │   ├── start-server.sh
│   │   ├── stop-server.sh
│   │   └── palworld-shutdown.sh
│   └── .env.example
├── docs/
│   ├── architecture.md
│   ├── operations.md
│   └── roadmap.md
└── README.md
```

A árvore acima representa os componentes conhecidos do projeto; confira o conteúdo real do checkout antes de assumir que todos os arquivos opcionais ou diretórios futuros já existem.

## Provisionamento com Terraform

Os arquivos Terraform de produção ficam em `infra/terraform/environments/production`.

```bash
cd infra/terraform/environments/production
terraform init
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
```

Revise sempre o `terraform plan` antes de aplicar. Em especial, confirme que alterações em metadata ou scripts não provoquem substituição da VM. O projeto já passou por uma migração do atributo `metadata_startup_script` para `metadata["startup-script"]`, aplicada sem destruir ou substituir a instância.

## Bootstrap da VM

O `startup-script.sh` prepara a VM, configura Docker/Compose, monta o disco persistente, baixa o artefato do bucket de deployment, recupera o secret e inicia o container.

O bootstrap foi validado manualmente na VM com:

```bash
sudo /usr/bin/google_metadata_script_runner startup
```

Esse comando executa novamente o startup script; use-o conscientemente, pois ele pode repetir etapas de instalação e deployment. Não formate o disco de dados durante troubleshooting.

## Secret Manager e `.env`

O secret `palworld-server-env` contém as variáveis privadas usadas pelo servidor. A service account da VM possui `roles/secretmanager.secretAccessor` no secret.

Para publicar uma nova versão a partir do arquivo local:

```bash
gcloud secrets versions add palworld-server-env \
  --project=palworld-cloud-2026 \
  --data-file=server/.env
```

O arquivo `server/.env` deve permanecer fora do Git e fora do artefato de deployment. Versione somente `server/.env.example`, sem valores reais de segredo. Nunca cole o conteúdo do `.env` em issues, logs ou documentação.

## Docker e servidor

O helper executa o script real da imagem:

```sh
#!/bin/sh
set -eu

exec /bin/sh /pal/Package/PalServer.sh "$@"
```

O caminho foi corrigido durante o troubleshooting: o caminho antigo `/pal/Package/Pal/PalServer.sh` não existia. O container foi iniciado e os logs apresentaram `Running Palworld dedicated server on :8211`.

Comandos úteis na VM:

```bash
sudo docker ps -a
sudo docker logs --tail 100 palworld-server
sudo docker port palworld-server
```

Para operar o Compose instalado na VM:

```bash
sudo docker compose \
  -f /opt/palworld-gcp-infrastructure-server/server/docker/compose.yaml \
  --project-directory /opt/palworld-gcp-infrastructure-server/server/docker \
  ps
```

## Agendamentos

Cloud Scheduler está configurado com fuso `America/Sao_Paulo`:

| Job | Cron | Horário / dias |
|---|---|---|
| `palworld-start-weekdays` | `0 22 * * 1-4` | 22h, segunda a quinta |
| `palworld-start-weekend` | `0 20 * * 0,5,6` | 20h, sexta a domingo |
| `palworld-stop-weekdays` | `5 1 * * 1-5` | 01h05, segunda a sexta |
| `palworld-stop-weekend` | `5 4 * * 0,6` | 04h05, sábado e domingo |

Os jobs foram criados via Terraform. A existência dos agendamentos não comprova que os fluxos completos de inicialização e encerramento já foram testados.

## Cloud Run: shutdown gracioso

O job `palworld-shutdown` acessa a VM por IAP/SSH e executa `/usr/local/sbin/palworld-shutdown`. O fluxo pretendido é encerrar o servidor, garantir o salvamento, realizar backup e somente então desligar a VM. Se o encerramento remoto ou o backup falhar, o job deve falhar e não desligar a VM.

A imagem implantada foi publicada em Artifact Registry em `southamerica-west1`. Consulte [docs/architecture.md](docs/architecture.md) para o desenho de responsabilidades e [docs/operations.md](docs/operations.md) para os testes operacionais pendentes.

## Custos

Foi criado um orçamento de referência de R$ 150/mês, com alertas em 50%, 80% e 100%. **Budget alerts não bloqueiam gastos automaticamente.** Desligar a VM reduz o custo de computação, mas discos, buckets, IP e outros recursos podem continuar gerando cobrança.

## Segurança

- Não versionar `.env`, credenciais, chaves privadas ou arquivos de estado Terraform.
- Aplicar menor privilégio às service accounts.
- Manter a porta de jogo UDP 8211 como exposição pública necessária ao jogo.
- Manter a porta TCP 8212 restrita a localhost, conforme Compose atual.
- Não expor a API administrativa do Palworld diretamente à internet.
- Preservar o disco de dados durante alterações e troubleshooting.
- Revisar o plano Terraform antes de cada aplicação.

## Próximas etapas

1. Validar firewall e conexão externa ao jogo.
2. Gerar e publicar um novo artefato de deployment contendo o `helper.sh` corrigido.
3. Testar backup e restauração em local seguro, sem sobrescrever os saves de produção.
4. Executar e validar o Cloud Run Job de shutdown.
5. Validar os quatro agendamentos de start/stop.
6. Testar recuperação após reboot da VM.
7. Revisar logging, IAM, retenção e custos.
8. Evoluir para o Server Manager, API e dashboard conforme [docs/roadmap.md](docs/roadmap.md).

## Documentação complementar

- [Arquitetura técnica](docs/architecture.md) — componentes, fluxos e responsabilidades.
- [Operação e troubleshooting](docs/operations.md) — comandos, deployment, backup/restore e validações.
- [Roadmap](docs/roadmap.md) — visão de produto e funcionalidades futuras.

---

Projeto prático de Cloud Engineering, Infrastructure as Code e automação de infraestrutura.
