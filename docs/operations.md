# Operação, deployment e troubleshooting

Este documento reúne procedimentos operacionais conhecidos para a infraestrutura Palworld na GCP. Execute comandos com atenção ao projeto e ambiente selecionados. Não execute operações destrutivas em discos, saves ou recursos Terraform sem revisar o impacto.

## 1. Contexto operacional

```text
Project: palworld-cloud-2026
VM:      palworld-server
Zone:    southamerica-west1-a
Region:  southamerica-west1
```

A VM usa Docker Compose em `/opt/palworld-gcp-infrastructure-server/server/docker/compose.yaml`. O diretório persistente de dados é `/mnt/palworld-data`.

## 2. Verificações básicas na VM

### Estado da instância

No ambiente local com `gcloud`:

```bash
gcloud compute instances describe palworld-server \
  --project=palworld-cloud-2026 \
  --zone=southamerica-west1-a \
  --format='get(status)' 
```

### Estado do container e logs

Na VM:

```bash
sudo docker ps -a
sudo docker logs --tail 100 palworld-server
sudo docker port palworld-server
```

Sinais de inicialização observados durante a validação:

```text
Game version is v1.0.5.102999
Running Palworld dedicated server on :8211
```

Uma mensagem antiga de erro no início do log pode corresponder a uma tentativa anterior do container. Verifique a sequência temporal e o estado atual, não apenas a primeira linha.

### Compose

```bash
sudo docker compose \
  -f /opt/palworld-gcp-infrastructure-server/server/docker/compose.yaml \
  --project-directory /opt/palworld-gcp-infrastructure-server/server/docker \
  ps
```

Não reinicie o container sem necessidade quando estiver apenas consultando seu estado.

## 3. Firewall e conectividade

A porta do jogo é `8211/udp`. O Docker publica a porta em IPv4 e IPv6; isso não comprova, por si só, que a regra de firewall GCP permite tráfego externo.

Verifique as regras da VPC:

```bash
gcloud compute firewall-rules list \
  --project=palworld-cloud-2026 \
  --filter='network:palworld-vpc' \
  --format='table(name,direction,allowed,sourceRanges,targetTags)'
```

Confirme que existe regra ingress UDP 8211 aplicável à VM, seja por target tag ou outro mecanismo configurado. Não abra portas administrativas desnecessárias. A porta `8212/tcp` permanece vinculada a localhost no Compose atual.

Depois, teste a conexão a partir de um cliente Palworld fora da VM. Um teste local no host não substitui o teste externo.

## 4. Secret Manager

O secret usado pela VM é `palworld-server-env`. Para listar versões sem revelar seu conteúdo:

```bash
gcloud secrets versions list palworld-server-env \
  --project=palworld-cloud-2026
```

Para publicar nova versão a partir do `.env` local:

```bash
gcloud secrets versions add palworld-server-env \
  --project=palworld-cloud-2026 \
  --data-file=server/.env
```

Não use `cat server/.env`, não cole valores em logs e não passe segredos como argumentos literais no terminal. Confirme que `server/.env` está ignorado pelo Git.

## 5. Deployment artifact

O startup script baixa um pacote de deployment do bucket `palworld-cloud-2026-deployments`. O pacote deve conter somente arquivos necessários para instalar e executar o servidor, incluindo scripts, Compose, helper e exemplos de configuração. Não deve conter `server/.env`, credenciais, `.git`, `.venv`, caches ou dados de save.

O artefato anterior foi publicado em um caminho de release sob:

```text
gs://palworld-cloud-2026-deployments/releases/
```

O helper foi corrigido depois que o artefato inicial foi produzido. Portanto, gere um novo pacote a partir do checkout corrigido e atualize a referência de release usada pelo startup script/metadata conforme o mecanismo existente no projeto.

Antes de publicar, confira o conteúdo do arquivo:

```bash
tar -tzf caminho/do/palworld-server.tar.gz
```

Calcule hash:

```bash
sha256sum caminho/do/palworld-server.tar.gz
```

Depois de publicar, confirme objeto, tamanho e caminho no bucket. Não reutilize o identificador de release antigo para conteúdo diferente.

> Os comandos exatos de empacotamento e publicação dependem do script de release existente no repositório. Consulte os scripts reais antes de executar; não invente um comando de build que possa incluir arquivos privados.

## 6. Terraform: validar antes de aplicar

```bash
cd infra/terraform/environments/production
terraform fmt -recursive
terraform validate
terraform plan
```

Revise especialmente alterações em `google_compute_instance`, metadata, disks, network e service accounts. Uma mudança de atributo pode propor substituição da VM. Não aplique se o plano mostrar `-/+` para a VM sem entender a causa e planejar a preservação dos dados.

A atualização do startup script foi migrada para `metadata["startup-script"]` e aplicada sem substituir a VM. Preserve esse padrão no código atual.

## 7. Backup e restauração

Buckets:

```text
gs://palworld-cloud-2026-backups
```

O procedimento deve garantir consistência do mundo: solicitar save/encerramento seguro antes de copiar os arquivos, quando o mecanismo de backup assim exigir.

### Validação de backup

1. Executar o fluxo de backup previsto pelo script `server/scripts/backup.sh` ou pelo shutdown remoto.
2. Confirmar que o comando terminou com sucesso.
3. Listar o objeto criado no bucket e conferir nome, tamanho e timestamp.
4. Confirmar que o backup contém a estrutura esperada dos saves, sem expor dados privados.

Exemplo de inspeção do bucket:

```bash
gcloud storage ls --recursive gs://palworld-cloud-2026-backups
```

### Restauração

O projeto contém `server/scripts/restore.sh`. Antes de executá-lo:

1. Identifique exatamente o backup de origem.
2. Confirme que a VM/servidor não está gravando no mesmo diretório.
3. Preserve uma cópia do estado atual.
4. Restaure em diretório de teste ou janela de manutenção controlada.
5. Verifique permissões e integridade dos arquivos.
6. Só então retome o servidor.

**Não execute restauração sobre `/mnt/palworld-data/Saved` em produção sem validar o script, o backup e o plano de rollback.** Os detalhes de flags e caminhos devem ser lidos no script real antes do uso.

## 8. Cloud Run Job de shutdown

Job:

```text
palworld-shutdown
```

Imagem implantada:

```text
southamerica-west1-docker.pkg.dev/palworld-cloud-2026/palworld-shutdown/shutdown-orchestrator:v1
```

O job usa IAP/SSH para executar `/usr/local/sbin/palworld-shutdown` na VM. A condição de segurança esperada é: só desligar a VM depois de confirmar shutdown gracioso e backup bem-sucedido.

Antes do primeiro teste operacional:

- confirme que o servidor está em estado saudável;
- confirme que há backup recente e recuperável;
- confira logs do Cloud Run Job;
- acompanhe o estado da VM;
- tenha um plano de recuperação caso o job falhe.

Não considere o job validado apenas porque foi criado pelo Terraform. O teste precisa demonstrar o comportamento real, inclusive em caso de falha.

## 9. Cloud Scheduler

Listar jobs:

```bash
gcloud scheduler jobs list --location=southamerica-east1 \
  --project=palworld-cloud-2026
```

Cron configurado em `America/Sao_Paulo`:

| Job | Cron |
|---|---|
| `palworld-start-weekdays` | `0 22 * * 1-4` |
| `palworld-start-weekend` | `0 20 * * 0,5,6` |
| `palworld-stop-weekdays` | `5 1 * * 1-5` |
| `palworld-stop-weekend` | `5 4 * * 0,6` |

Os horários de stop cruzam a meia-noite em relação ao início da sessão. Verifique cuidadosamente a semântica dos dias da semana e o efeito de cada cron antes de alterar os schedules.

## 10. Troubleshooting conhecido

### 10.1 DNS / Metadata Server

Sintoma original:

```text
curl: (6) Could not resolve host: storage.googleapis.com
```

Diagnóstico: regras locais `iptables OUTPUT` e `ip6tables OUTPUT` bloqueavam processos não-root de consultar o Metadata Server. A regra IPv4 foi removida ao vivo e as regras `OUTPUT` foram removidas do startup script. A proteção correspondente em `DOCKER-USER` foi mantida.

Depois da correção, Metadata Server, resolução DNS e HTTPS para `storage.googleapis.com` responderam. Se o problema reaparecer, inspecione regras locais antes de alterar firewall GCP:

```bash
sudo nft list ruleset
sudo iptables -S OUTPUT
sudo ip6tables -S OUTPUT
```

### 10.2 Secret Manager retornando 404

Sintoma: acesso a `versions/latest:access` retornava 404. Causa identificada: o secret existia, mas não tinha nenhuma versão. Foi criada a versão 1 a partir de `server/.env`. Antes de investigar IAM, confira se há versão habilitada:

```bash
gcloud secrets versions list palworld-server-env \
  --project=palworld-cloud-2026
```

### 10.3 `PalServer.sh` não encontrado

Sintoma:

```text
/bin/sh: 0: cannot open /pal/Package/Pal/PalServer.sh: No such file
```

A imagem continha o arquivo em `/pal/Package/PalServer.sh`. O `server/docker/helper.sh` foi corrigido para usar esse caminho. Confira tanto a cópia local quanto a instalada na VM antes de gerar um novo release.

### 10.4 Cloud Logging PermissionDenied

O bootstrap terminou com sucesso, mas exibiu uma mensagem de permissão negada para `logging.logEntries.create`. Isso é uma questão de permissão de logging e não foi a causa da falha anterior de DNS ou do helper. Revise se a VM precisa enviar logs ao Cloud Logging e, se necessário, conceda somente a permissão apropriada.

## 11. Checklist de operação

### Antes de uma mudança

- [ ] Confirmar projeto e ambiente.
- [ ] Verificar estado da VM e do container.
- [ ] Confirmar backup recente quando houver risco aos saves.
- [ ] Revisar `git diff` e `git status`.
- [ ] Revisar `terraform plan` se houver infraestrutura.
- [ ] Confirmar que `.env` e credenciais não serão publicados.

### Após deployment

- [ ] Confirmar artefato e SHA-256.
- [ ] Confirmar bootstrap sem erro fatal.
- [ ] Confirmar container `Up`.
- [ ] Confirmar logs de inicialização do Palworld.
- [ ] Confirmar `8211/udp` publicada.
- [ ] Testar conexão externa.
- [ ] Confirmar que os saves persistem.

### Após shutdown

- [ ] Confirmar encerramento gracioso.
- [ ] Confirmar backup no bucket.
- [ ] Confirmar resultado do Cloud Run Job.
- [ ] Confirmar VM desligada somente após sucesso.

## 12. Cuidados essenciais

- Não formatar o disco persistente durante troubleshooting.
- Não apagar diretórios de saves para corrigir problemas de container.
- Não restaurar backup por cima da produção sem cópia e plano de rollback.
- Não expor `.env`, conteúdo de secrets ou chaves privadas.
- Não conceder permissões amplas para contornar erros de IAM.
- Não assumir que uma porta publicada pelo Docker está liberada no firewall GCP.
- Não assumir que Scheduler/Cloud Run está validado até testar a execução real.
