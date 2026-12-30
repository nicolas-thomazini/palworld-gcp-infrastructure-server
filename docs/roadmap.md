# Roadmap — Palworld GCP Infrastructure

Este roadmap preserva a visão original do projeto e atualiza o estado das entregas. Ele separa o que já foi implementado na infraestrutura do que ainda é evolução planejada.

## 1. Visão do produto

O projeto começou como um laboratório prático de Cloud Engineering e pretende evoluir para uma plataforma de administração de um servidor dedicado Palworld. Além de hospedar o jogo, a visão de longo prazo inclui controle da VM, gerenciamento de sessões, configurações do mundo, jogadores, backups, notificações e observabilidade.

## 2. Estado atual

### Infraestrutura implementada

- [x] Projeto GCP e billing habilitados.
- [x] Budget mensal de referência de R$ 150 com alertas 50%, 80% e 100%.
- [x] VPC e subnet.
- [x] Compute Engine `palworld-server`.
- [x] Disco persistente separado para dados do jogo.
- [x] Buckets de deployment e backup.
- [x] Secret Manager e primeira versão do secret.
- [x] Service accounts e IAM necessários aos fluxos implantados.
- [x] Startup script e bootstrap da VM.
- [x] Docker e Docker Compose.
- [x] Container Palworld iniciado e log indicando execução na porta 8211.
- [x] Cloud Run Job `palworld-shutdown` provisionado.
- [x] Quatro Cloud Scheduler jobs provisionados.
- [x] Correção de DNS/Metadata Server no startup script.
- [x] Correção do caminho do `PalServer.sh` no helper local e na VM.

### Validações ainda pendentes

- [ ] Conexão externa de um cliente Palworld.
- [ ] Regra de firewall UDP 8211 confirmada e testada.
- [ ] Novo artefato publicado com o helper corrigido.
- [ ] Backup validado no Cloud Storage.
- [ ] Restauração testada em ambiente/local seguro.
- [ ] Shutdown gracioso completo validado.
- [ ] Cloud Run Job testado manualmente.
- [ ] Quatro schedules testados ponta a ponta.
- [ ] Recuperação após reboot da VM validada.
- [ ] Permissões de Cloud Logging revisadas.

## 3. Roadmap por fases

### Fase 00 — Repositório e documentação

- [x] Criar repositório e branch de trabalho.
- [x] Definir estrutura de infraestrutura e servidor.
- [x] Documentar arquitetura implantada.
- [ ] Revisar `.gitignore` e proteger arquivos sensíveis.
- [ ] Consolidar documentação e manter histórico de decisões.
- [ ] Definir convenção de commits e Pull Requests.

### Fase 01 — Fundação GCP

- [x] Criar projeto `palworld-cloud-2026`.
- [x] Vincular billing.
- [x] Configurar budget e alertas.
- [x] Habilitar APIs necessárias à implantação atual.
- [x] Definir região e zona.
- [x] Configurar service accounts e IAM para os fluxos existentes.

### Fase 02 — Terraform

- [x] Configurar provider Google e versões.
- [x] Criar módulos e ambiente de produção.
- [x] Provisionar VPC e subnet.
- [x] Provisionar VM e discos.
- [x] Provisionar buckets, Secret Manager, Cloud Run Job e Scheduler.
- [x] Validar e aplicar Terraform.
- [x] Migrar startup script para metadata sem substituir a VM.
- [ ] Revisar outputs, documentação e processo de mudança.
- [ ] Considerar backend remoto e locking do state, se ainda não estiverem configurados.

### Fase 03 — Linux e Compute Engine

- [x] Preparar Ubuntu e dependências pelo startup script.
- [x] Configurar Docker e Docker Compose.
- [x] Preparar e montar disco persistente.
- [x] Corrigir acesso ao Metadata Server e DNS.
- [x] Validar download do Cloud Storage.
- [ ] Testar reboot e remontagem automática do disco.
- [ ] Revisar logs e observabilidade da VM.

### Fase 04 — Docker e servidor Palworld

- [x] Configurar imagem do servidor.
- [x] Configurar Compose, usuário não-root e portas.
- [x] Persistir saves em disco separado.
- [x] Corrigir o caminho do `PalServer.sh`.
- [x] Iniciar container e observar log de execução na porta 8211.
- [ ] Testar conexão de jogadores externos.
- [ ] Validar configuração do mundo e limites de jogadores.
- [ ] Documentar atualização segura da imagem.

### Fase 05 — Operação, backup e recuperação

- [x] Criar scripts de start, stop, backup, restore e renderização de configuração no projeto.
- [x] Configurar bucket de backup.
- [x] Implementar a integração de shutdown com backup no fluxo de orquestração.
- [ ] Validar backup real e integridade.
- [ ] Testar restore sem sobrescrever a produção.
- [ ] Definir política de retenção e limpeza.
- [ ] Documentar recuperação de desastre.

### Fase 06 — Agendamento e shutdown

- [x] Provisionar Cloud Run Job de shutdown.
- [x] Provisionar schedules de start e stop.
- [x] Configurar timezone `America/Sao_Paulo`.
- [ ] Testar start agendado.
- [ ] Testar shutdown gracioso e backup.
- [ ] Testar comportamento em falha e confirmar que a VM não é desligada indevidamente.
- [ ] Validar execução e histórico dos quatro jobs.

### Fase 07 — Server Manager API

**Planejado:** backend Java com Spring Boot, executado como serviço separado, por exemplo em Cloud Run. Não está incluído no Cloud Run Job atual.

Funcionalidades previstas:

- [ ] Criar projeto Spring Boot e estrutura de módulos.
- [ ] Definir autenticação e autorização administrativa.
- [ ] Integrar Compute Engine API para start, stop e status da VM.
- [ ] Consultar saúde e disponibilidade do servidor.
- [ ] Integrar REST API do Palworld, respeitando os endpoints suportados pela versão instalada.
- [ ] Consultar jogadores conectados.
- [ ] Implementar ações administrativas autorizadas, como mensagens, kick e ban, se suportadas.
- [ ] Consultar e atualizar configurações suportadas do mundo.
- [ ] Expor endpoints para backups, histórico e agendamentos.
- [ ] Implementar idempotência, auditoria e tratamento de falhas.
- [ ] Implantar API no Cloud Run.

### Fase 08 — Notificações

**Planejado:** avaliar Discord como primeiro canal de notificação.

- [ ] Definir canal e modelo de autenticação.
- [ ] Notificar início e disponibilidade do servidor.
- [ ] Notificar encerramento agendado e avisos aos jogadores.
- [ ] Notificar backup concluído ou com falha.
- [ ] Notificar falhas de VM, container e aplicação.
- [ ] Registrar horário, evento, destinatário e resultado.
- [ ] Tratar duplicidade e falha de envio.

### Fase 09 — Frontend administrativo

**Planejado:** React e TypeScript.

- [ ] Criar aplicação e estrutura de componentes.
- [ ] Criar dashboard com status do servidor e VM.
- [ ] Implementar controles de start/stop autorizados.
- [ ] Criar visualização e edição de agendamentos.
- [ ] Criar consulta de jogadores.
- [ ] Criar gerenciamento de configurações do mundo.
- [ ] Criar tela de backups e restauração.
- [ ] Criar histórico de eventos e notificações.
- [ ] Integrar com a API Spring Boot.
- [ ] Configurar hospedagem e HTTPS.

### Fase 10 — Observabilidade e segurança

- [ ] Revisar IAM por princípio de menor privilégio.
- [ ] Revisar regras de firewall e exposição de portas.
- [ ] Configurar Cloud Logging adequadamente.
- [ ] Definir métricas e dashboards Cloud Monitoring.
- [ ] Criar alertas de disponibilidade e falha.
- [ ] Monitorar custos reais e revisar o budget.
- [ ] Definir retenção de logs e backups.
- [ ] Fazer revisão de segurança da API e do painel.

### Fase 11 — CI/CD e entrega

- [ ] Definir pipeline GitHub Actions.
- [ ] Automatizar lint e testes de scripts.
- [ ] Automatizar `terraform fmt` e `terraform validate`.
- [ ] Automatizar build e publicação de artefatos.
- [ ] Definir aprovação antes de mudanças de infraestrutura.
- [ ] Definir estratégia de releases e rollback.
- [ ] Documentar operação final.

## 4. Funcionalidades administrativas desejadas

### Controle da VM e sessões

- Consultar estado da VM e disponibilidade do jogo.
- Inicializar ou desligar manualmente com controles de segurança.
- Consultar endereço de conexão e métricas disponíveis.
- Consultar próxima sessão agendada.
- Habilitar/desabilitar ou ajustar agendamentos pelo painel.
- Criar sessões extraordinárias.

### Encerramento de sessão

A visão original previa avisar os jogadores, aguardar 15 minutos, enviar aviso final, salvar o mundo, encerrar o servidor, executar backup e desligar a VM. O fluxo implementado atualmente precisa ser validado e comparado com essa experiência desejada antes de afirmar que avisos in-game e espera de 15 minutos estão disponíveis.

### Configurações do mundo

A interface poderá administrar parâmetros suportados de `PalWorldSettings.ini`, como taxas de experiência, spawn, coleta, drops, captura, incubação e velocidade do ciclo dia/noite. A implementação deverá validar os parâmetros aceitos pela versão do servidor e identificar quais exigem reinicialização.

### Jogadores

A integração com a REST API do Palworld poderá fornecer informações de servidor e jogadores, além de ações administrativas que a API instalada efetivamente suporte. Não presumir que todos os endpoints ou campos estejam disponíveis em todas as versões.

## 5. Princípios de desenvolvimento

- Um único ambiente GCP de execução: produção.
- Branches `feature/*`, `fix/*`, `docs/*` e `hotfix/*` para desenvolvimento.
- Revisar mudanças e testes antes de integrar à `main`.
- Não criar ambiente de homologação separado nesta primeira versão.
- Não avançar para a próxima etapa operacional sem validar a anterior.
- Preservar dados persistentes e segredos em todas as mudanças.
- Registrar decisões técnicas e resultados de troubleshooting.

## 6. Próxima sequência recomendada

1. Revisar Git e `.gitignore`; confirmar que `.env`, credenciais e state não serão commitados.
2. Gerar novo artefato com `helper.sh` corrigido e publicar release identificável.
3. Confirmar firewall UDP 8211 e testar conexão de cliente externo.
4. Validar backup e restore de forma segura.
5. Testar Cloud Run Job e comportamento em falha.
6. Validar Cloud Scheduler e recuperação após reboot.
7. Só então iniciar a API administrativa e o frontend.
