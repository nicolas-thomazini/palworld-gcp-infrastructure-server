# Arquitetura técnica — Palworld GCP Infrastructure

Este documento descreve a arquitetura implantada e separa os componentes existentes das funcionalidades planejadas. Os nomes e configurações refletem o estado conhecido do projeto em 30/12/2026; valide o estado atual na GCP antes de usar este documento como inventário operacional.

## 1. Contexto e limites

A solução atual hospeda um servidor dedicado Palworld em uma VM Compute Engine. Terraform provisiona a infraestrutura. O startup script prepara o sistema operacional e instala o servidor. Cloud Scheduler controla os horários de start/stop. O Cloud Run Job `palworld-shutdown` coordena o encerramento seguro e o backup.

O backend administrativo Java/Spring Boot e o frontend React/TypeScript pertencem ao roadmap, não à arquitetura atualmente implantada. O Cloud Run Job existente não deve ser confundido com uma API administrativa persistente.

## 2. Recursos e localização

| Componente | Valor |
|---|---|
| GCP Project | `palworld-cloud-2026` |
| VPC | `palworld-vpc` |
| Subnet | `palworld-subnet` |
| VM | `palworld-server` |
| Região / zona da VM | `southamerica-west1` / `southamerica-west1-a` |
| Tipo da VM | `e2-standard-4` |
| Disco de boot | 30 GB |
| Disco de dados | 50 GB |
| Service account da VM | `palworld-server@palworld-cloud-2026.iam.gserviceaccount.com` |
| Secret Manager | `palworld-server-env` |
| Bucket de deployment | `palworld-cloud-2026-deployments` |
| Bucket de backup | `palworld-cloud-2026-backups` |
| Cloud Run Job | `palworld-shutdown` |
| Imagem do job | `southamerica-west1-docker.pkg.dev/palworld-cloud-2026/palworld-shutdown/shutdown-orchestrator:v1` |
| Timezone | `America/Sao_Paulo` |

## 3. Camadas

### 3.1 Rede

A VM está conectada à VPC `palworld-vpc` e subnet `palworld-subnet`. A porta do jogo é `8211/udp`. O Compose publica `8212/tcp` somente em `127.0.0.1`, não como endpoint público.

A regra efetiva de firewall GCP para UDP 8211 deve ser confirmada com `gcloud compute firewall-rules list`; não deduza sua existência apenas pelo mapeamento de portas do Docker. O mapeamento Docker publica a porta no host, mas a conectividade externa também depende das regras de firewall GCP, tags/alvos, rotas e rede do cliente.

### 3.2 Compute Engine e armazenamento

A VM `palworld-server` executa Ubuntu Server e Docker. O disco de dados separado é montado em `/mnt/palworld-data`; o Compose monta `/mnt/palworld-data/Saved` no caminho de saves do container (`/pal/Package/Pal/Saved`). O disco de dados deve sobreviver à recriação do container e ao ciclo de vida da VM.

Não execute `mkfs`, formatação ou limpeza recursiva no disco de dados durante troubleshooting. Antes de qualquer restauração, confirme o destino e preserve uma cópia do estado atual.

### 3.3 Container Palworld

Imagem:

```text
ghcr.io/pocketpairjp/palserver:v1.0.5.102999
```

Nome do container: `palworld-server`.

O Compose executa com UID/GID `999:999`, `no-new-privileges`, `stop_grace_period: 2m` e política de restart `no`. A porta de jogo é `8211/udp`; a porta auxiliar `8212/tcp` é local.

O `helper.sh` substitui o entrypoint original e chama:

```sh
exec /bin/sh /pal/Package/PalServer.sh "$@"
```

O caminho anterior `/pal/Package/Pal/PalServer.sh` estava incorreto. A imagem foi inspecionada e o arquivo foi encontrado em `/pal/Package/PalServer.sh`.

### 3.4 Configuração sensível

O secret `palworld-server-env` armazena as variáveis privadas. A VM recupera `versions/latest` por meio da service account dedicada, autorizada com `roles/secretmanager.secretAccessor` no secret.

O `.env` real não faz parte do pacote de deployment e não deve ser versionado. O `.env.example` serve apenas como modelo sem segredos.

### 3.5 Artefatos e backups

O bucket `palworld-cloud-2026-deployments` guarda pacotes de release usados pelo startup script. O bucket `palworld-cloud-2026-backups` é destinado aos backups dos dados persistentes. São finalidades distintas: artefatos de instalação não substituem backups dos saves.

## 4. Fluxo de bootstrap

1. Compute Engine inicia a VM e executa o startup script armazenado em metadata.
2. O script instala/prepara dependências e Docker/Compose.
3. O disco persistente é identificado e montado sem formatar um filesystem existente.
4. O pacote de deployment é baixado do bucket de deployment.
5. O secret `palworld-server-env` é acessado pela identidade da VM.
6. Os arquivos do servidor são instalados no diretório de aplicação.
7. O Compose inicia o container Palworld.
8. O servidor deve registrar em log a versão e a mensagem de execução na porta 8211.

O bootstrap foi executado manualmente para validação com `sudo /usr/bin/google_metadata_script_runner startup`. A execução terminou com status 0 e apresentou `Palworld VM bootstrap completed successfully`. Houve uma mensagem secundária de permissão negada para `logging.logEntries.create`; isso não impediu a conclusão do bootstrap, mas logging deve ser revisado separadamente.

## 5. Fluxo de inicialização agendada

Cloud Scheduler chama a operação de start da VM nos horários definidos. A VM inicia e o startup script prepara o ambiente e inicia o servidor. O Scheduler controla a instância; não substitui a verificação de saúde do processo Palworld.

Cron jobs conhecidos:

| Job | Expressão |
|---|---|
| `palworld-start-weekdays` | `0 22 * * 1-4` |
| `palworld-start-weekend` | `0 20 * * 0,5,6` |

Timezone: `America/Sao_Paulo`.

## 6. Fluxo de shutdown

Cloud Scheduler dispara o Cloud Run Job `palworld-shutdown` nos horários de encerramento. O job acessa a VM por IAP/SSH e executa `/usr/local/sbin/palworld-shutdown`.

Fluxo pretendido:

1. O job inicia e alcança a VM via IAP.
2. O script remoto solicita o encerramento gracioso do Palworld.
3. O processo aguarda o salvamento do mundo e a finalização do servidor.
4. O backup dos dados é executado e validado.
5. Somente após sucesso do shutdown e do backup a VM é desligada.
6. Se a operação remota ou o backup falhar, o job retorna falha e a VM permanece ligada.

Cron jobs conhecidos:

| Job | Expressão |
|---|---|
| `palworld-stop-weekdays` | `5 1 * * 1-5` |
| `palworld-stop-weekend` | `5 4 * * 0,6` |

Os jobs existem, mas o fluxo ponta a ponta ainda deve ser testado. Não considerar a política validada até observar logs, backup no bucket e estado final da VM.

## 7. Identidades e permissões

- A VM usa `palworld-server@palworld-cloud-2026.iam.gserviceaccount.com`.
- A service account da VM possui acesso de leitura ao secret `palworld-server-env` via `roles/secretmanager.secretAccessor`.
- O Cloud Run Job utiliza uma identidade própria e permissões específicas para executar a operação remota e desligar a VM.
- O Scheduler utiliza identidade própria para invocar os alvos configurados.

Evite conceder `Owner` ou `Editor` como solução rápida. Ajuste permissões por recurso e ação necessária. Os papéis e bindings exatos devem ser conferidos nos arquivos Terraform e no IAM atual antes de alterações.

## 8. Decisão de rede/DNS encontrada

O bootstrap falhava ao resolver `storage.googleapis.com`. A investigação encontrou regras locais em `OUTPUT` que rejeitavam tráfego de processos não-root para o Metadata Server (`169.254.169.254` e o endereço IPv6 correspondente). Isso também afetava o resolvedor de DNS da VM.

A correção removeu as regras `OUTPUT` e manteve o bloqueio correspondente na chain Docker `DOCKER-USER`. Depois disso, Metadata Server e resolução DNS voltaram a funcionar. A causa não era uma regra egress deny na VPC.

## 9. Limites e componentes futuros

Não fazem parte da implantação atual, salvo implementação posterior:

- API administrativa Java/Spring Boot;
- frontend React/TypeScript;
- autenticação de administradores no painel;
- gestão dinâmica de horários pelo painel;
- notificações Discord;
- gestão de jogadores via REST API;
- alteração de configurações do mundo pelo painel;
- dashboards e alertas completos de Cloud Monitoring.

Esses itens estão descritos em `roadmap.md` e não devem ser apresentados como funcionalidades já disponíveis.
