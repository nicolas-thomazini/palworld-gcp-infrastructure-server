# Palworld GCP Infrastructure

> Infraestrutura em Google Cloud Platform para hospedar, administrar e automatizar um servidor dedicado de Palworld.
---

## 1. Sobre o projeto

O **Palworld GCP Infrastructure** é um projeto prático de Cloud Engineering cujo objetivo é provisionar e administrar um servidor dedicado de Palworld utilizando Google Cloud Platform.

Além da hospedagem do jogo, será desenvolvido um sistema de gerenciamento para controlar a infraestrutura, automatizar os horários de funcionamento, administrar configurações do mundo, consultar jogadores, executar backups e emitir notificações.

O projeto combina conhecimentos de:

- Google Cloud Platform.
- Infrastructure as Code.
- Linux e administração de servidores.
- Docker e containers.
- Desenvolvimento de APIs.
- Automação e agendamento.
- Monitoramento e observabilidade.
- Gerenciamento de custos em cloud.

### Objetivos principais

- Provisionar a infraestrutura utilizando Terraform.
- Hospedar o servidor dedicado em uma VM Linux.
- Executar o servidor utilizando Docker.
- Controlar a inicialização e o desligamento da VM.
- Implementar agendamento semanal.
- Desenvolver uma API administrativa com Java e Spring Boot.
- Desenvolver um painel web com React e TypeScript.
- Administrar configurações de gameplay.
- Consultar jogadores conectados.
- Implementar backups automáticos e manuais.
- Emitir notificações sobre eventos do servidor.
- Monitorar a infraestrutura e controlar custos.

## 2. Definições do projeto

| Propriedade                     | Valor                         |
| ------------------------------- | ----------------------------- |
| Repositório                     | `palworld-gcp-infrastructure` |
| GCP Project ID                  | `palworld-cloud-2026`         |
| Nome do projeto GCP             | Palworld Cloud Infrastructure |
| Cloud Provider                  | Google Cloud Platform         |
| Região inicialmente considerada | `southamerica-east1`          |
| Sistema operacional             | Ubuntu Server 24.04 LTS       |
| Infrastructure as Code          | Terraform                     |
| Containerização                 | Docker + Docker Compose       |
| Backend                         | Java + Spring Boot            |
| Frontend                        | React + TypeScript            |
| Orçamento mensal desejado       | R$ 150                        |

**Importante:** o Project ID está definido como identificador desejado, mas o projeto GCP ainda precisa ser criado. A disponibilidade da região, os tipos de máquina e os custos serão verificados antes da implantação.

## 3. Arquitetura

O projeto terá um único ambiente de execução: produção.

Não teremos uma VM separada de homologação. As alterações serão desenvolvidas em branches independentes, validadas por testes e integradas à `main` antes de serem implantadas no servidor.

### Visão geral

```text
                  ADMINISTRADOR
                       |
                       v
              REACT + TYPESCRIPT
                Web Dashboard
                       |
                       v
               SPRING BOOT API
                Server Manager
                       |
          +------------+-------------+
          |            |             |
          v            v             v
     COMPUTE API   PALWORLD API   NOTIFICATIONS
          |            |             |
          v            v             v
      GCP VM       GAME SERVER     ALERT CHANNEL
                       |
                       v
                DOCKER CONTAINER
                       |
                       v
                PERSISTENT DISK
                       |
                       v
                 CLOUD STORAGE
                    BACKUPS

                CLOUD SCHEDULER
                       |
                       v
                SPRING BOOT API
```

O backend deverá permanecer acessível mesmo quando a VM do Palworld estiver desligada. Por isso, a proposta é hospedá-lo em Cloud Run, com execução sob demanda.

O Cloud Scheduler será responsável por disparar os eventos de inicialização e encerramento, independentemente do estado da VM do jogo.

A interface web poderá ser hospedada separadamente como conteúdo estático.

## 4. Stack tecnológica

| Tecnologia            | Responsabilidade                      |
| --------------------- | ------------------------------------- |
| Google Cloud Platform | Infraestrutura                        |
| Compute Engine        | Máquina virtual                       |
| Ubuntu Server         | Sistema operacional                   |
| Terraform             | Provisionamento da infraestrutura     |
| Docker Engine         | Execução do servidor                  |
| Docker Compose        | Gerenciamento do container            |
| Bash                  | Scripts de automação                  |
| Java                  | Linguagem do backend                  |
| Spring Boot           | API administrativa                    |
| React                 | Interface web                         |
| TypeScript            | Tipagem do frontend                   |
| Cloud Run             | Hospedagem do backend                 |
| Cloud Scheduler       | Agendamento de operações              |
| Cloud Storage         | Armazenamento de backups              |
| Cloud Monitoring      | Métricas e alertas                    |
| Cloud Logging         | Centralização de logs                 |
| GitHub Actions        | Automação de CI/CD, em fase posterior |

## 5. Infraestrutura GCP

### Recursos previstos

| Recurso          | Finalidade                   |
| ---------------- | ---------------------------- |
| Compute Engine   | Hospedar o servidor Palworld |
| Persistent Disk  | Persistir dados do jogo      |
| VPC              | Rede da infraestrutura       |
| Subnet           | Segmentação da rede          |
| Firewall Rules   | Controle de tráfego          |
| Service Accounts | Identidade e permissões      |
| Cloud Run        | Backend administrativo       |
| Cloud Scheduler  | Agendamento semanal          |
| Cloud Storage    | Backups externos             |
| Cloud Monitoring | Métricas                     |
| Cloud Logging    | Logs                         |

### Dimensionamento inicial

A configuração inicialmente considerada para a VM é:

- 4 vCPUs.
- 16 GB de RAM.
- Disco persistente SSD.
- Ubuntu Server 24.04 LTS.

O dimensionamento definitivo será validado considerando a quantidade de jogadores, desempenho, disponibilidade regional e orçamento.

### Rede

O servidor deverá permitir:

- UDP 8211: conexão dos jogadores.
- Acesso administrativo restrito.
- Comunicação interna entre os componentes.

A API administrativa do Palworld não deverá ser exposta diretamente à internet.

## 6. Servidor dedicado Palworld

O servidor será executado utilizando Docker Engine e Docker Compose diretamente na VM.

A implementação deverá utilizar a imagem oficial disponibilizada pela Pocketpair, validando os parâmetros suportados pela versão instalada.

### Responsabilidades

- Inicialização automática do container.
- Persistência dos arquivos do mundo.
- Configuração do servidor.
- Gerenciamento de logs.
- Atualização do servidor.
- Salvamento dos dados.
- Backup e recuperação.

### Persistência

Os dados do mundo deverão ficar armazenados em volumes persistentes, independentes do ciclo de vida do container.

A recriação ou atualização do container não poderá resultar na perda dos saves.

## 7. Server Manager — aplicação administrativa

O Server Manager será responsável pelo gerenciamento centralizado do servidor e da infraestrutura.

### 7.1. Controle da VM

Funcionalidades:

- Inicializar a VM manualmente.
- Desligar a VM manualmente.
- Consultar o estado da VM.
- Consultar disponibilidade do servidor.
- Consultar endereço de conexão.
- Consultar utilização de CPU e memória.

A comunicação com a infraestrutura será realizada por meio da API do Compute Engine.

### 7.2. Agendamento semanal

O servidor deverá funcionar de acordo com uma programação semanal configurável.

**Programação inicial desejada:**

| Dias             | Abertura | Fechamento            |
| ---------------- | -------- | --------------------- |
| Segunda a quinta | 22:00    | 01:00 do dia seguinte |
| Sexta a domingo  | 20:00    | 04:00 do dia seguinte |

Fuso horário: `America/Sao_Paulo`.

O Cloud Scheduler deverá executar as operações nos horários configurados, inclusive quando o fechamento ocorrer no dia seguinte à abertura.

Funcionalidades futuras do painel:

- Ativar ou desativar agendamento.
- Alterar horários.
- Consultar próximas sessões.
- Criar sessões extraordinárias.
- Inicializar manualmente.
- Desligar manualmente.
- Consultar histórico de execuções.

### 7.3. Encerramento controlado

O encerramento deverá seguir uma sequência segura:

1. Identificar a solicitação de encerramento.
2. Notificar os jogadores conectados.
3. Aguardar 15 minutos.
4. Enviar aviso final.
5. Salvar o mundo.
6. Encerrar o servidor dedicado.
7. Desligar a VM.
8. Registrar o resultado.
9. Emitir notificação de conclusão.

A política será encerrar o servidor após os 15 minutos, mesmo que ainda existam jogadores conectados.

As operações deverão ser idempotentes, evitando desligamentos duplicados ou estados inconsistentes.

### 7.4. Configurações do mundo

O painel deverá permitir consultar e administrar as configurações suportadas pelo Palworld.

As configurações serão baseadas no arquivo `PalWorldSettings.ini`.

Exemplos de parâmetros:

| Parâmetro                   | Finalidade                         |
| --------------------------- | ---------------------------------- |
| `PalSpawnNumRate`           | Multiplicador de spawn de Pals     |
| `ExpRate`                   | Multiplicador de experiência       |
| `CollectionDropRate`        | Multiplicador de coleta            |
| `EnemyDropItemRate`         | Multiplicador de drops de inimigos |
| `PalCaptureRate`            | Multiplicador de captura           |
| `PalEggDefaultHatchingTime` | Tempo de incubação                 |
| `DeathPenalty`              | Penalidade ao morrer               |
| `DayTimeSpeedRate`          | Velocidade do dia                  |
| `NightTimeSpeedRate`        | Velocidade da noite                |

O painel deverá permitir:

- Consultar configurações atuais.
- Alterar valores.
- Validar os parâmetros.
- Aplicar alterações.
- Identificar configurações que exigem reinicialização.

### 7.5. Gerenciamento de jogadores

A integração utilizará a REST API oficial do Palworld, respeitando os endpoints disponíveis na versão instalada.

Funcionalidades planejadas:

- Consultar informações do servidor.
- Consultar jogadores conectados.
- Consultar informações disponíveis dos jogadores.
- Enviar mensagens.
- Expulsar jogadores.
- Administrar banimentos.
- Solicitar salvamento do mundo.
- Consultar métricas disponíveis.

### 7.6. Backups

O sistema deverá permitir:

- Backup manual.
- Backup automático.
- Envio de arquivos para Cloud Storage.
- Consulta do histórico de backups.
- Definição de retenção.
- Restauração de backups.

Os procedimentos deverão preservar a consistência dos arquivos do mundo, preferencialmente realizando o backup após o salvamento seguro do servidor.

## 8. Notificações e alertas

O projeto terá um módulo de notificações para comunicar eventos importantes.

O canal será definido durante a implementação. Discord será avaliado como primeira opção.

### Eventos previstos

| Evento                     | Destinatário              |
| -------------------------- | ------------------------- |
| Servidor iniciado          | Administrador             |
| Servidor disponível        | Administrador e jogadores |
| Servidor desligado         | Administrador e jogadores |
| Encerramento agendado      | Jogadores conectados      |
| Encerramento em 15 minutos | Jogadores conectados      |
| Backup concluído           | Administrador             |
| Backup com falha           | Administrador             |
| Falha ao iniciar VM        | Administrador             |
| Falha ao iniciar servidor  | Administrador             |
| Erro na aplicação          | Administrador             |

As notificações administrativas e as mensagens enviadas dentro do jogo serão implementadas como mecanismos distintos.

O sistema deverá registrar o evento, horário, destinatário e resultado do envio.

## 9. Segurança

Princípios:

- IAM seguindo o princípio do menor privilégio.
- Service Accounts específicas.
- Credenciais fora do código-fonte.
- Nenhuma chave privada no GitHub.
- API administrativa protegida.
- REST API do Palworld restrita à comunicação autorizada.
- Firewall com portas estritamente necessárias.
- HTTPS para interfaces administrativas.
- Proteção dos arquivos de configuração.
- Controle de acesso aos backups.

## 10. Controle de custos

**Orçamento mensal desejado: R$ 150.**

A VM será utilizada sob demanda, seguindo os horários programados.

A estimativa deverá considerar:

- Tempo de execução da VM.
- Tipo de máquina.
- Região.
- Persistent Disk.
- Endereço IP externo.
- Tráfego de rede.
- Cloud Storage.
- Cloud Run.
- Cloud Scheduler.
- Monitoramento e demais recursos associados.

Desligar a VM interrompe a cobrança de computação, mas não elimina necessariamente os custos de discos, armazenamento e outros recursos.

Serão configurados alertas de orçamento. Eles notificam sobre gastos, mas não representam um limite automático de cobrança.

Nenhum recurso de computação deverá ser provisionado antes de validarmos os custos.

## 11. Estrutura do repositório

```text
palworld-gcp-infrastructure/
│
├── infra/
│   └── terraform/
│       ├── modules/
│       ├── environments/
│       │   └── production/
│       ├── providers.tf
│       ├── versions.tf
│       ├── variables.tf
│       ├── main.tf
│       └── outputs.tf
│
├── server/
│   ├── docker/
│   │   └── compose.yaml
│   ├── config/
│   │   └── PalWorldSettings.ini.example
│   └── scripts/
│
├── backend/
│   ├── src/
│   ├── pom.xml
│   └── README.md
│
├── frontend/
│   ├── src/
│   ├── package.json
│   └── README.md
│
├── scripts/
│   ├── setup.sh
│   ├── start-server.sh
│   ├── stop-server.sh
│   └── backup.sh
│
├── docs/
│   ├── architecture.md
│   ├── deployment.md
│   ├── scheduling.md
│   ├── notifications.md
│   ├── security.md
│   └── cost-estimation.md
│
├── .gitignore
└── README.md
```

A estrutura poderá ser ajustada conforme avançarmos. Não precisamos criar todos os diretórios antecipadamente.

## 12. Estratégia de branches

Como teremos apenas um ambiente de execução, utilizaremos um fluxo simplificado:

| Branch      | Responsabilidade      |
| ----------- | --------------------- |
| `main`      | Código estável        |
| `feature/*` | Novas funcionalidades |
| `fix/*`     | Correções             |
| `docs/*`    | Documentação          |
| `hotfix/*`  | Correções urgentes    |

O fluxo será:

1. Criar uma branch para a alteração.
2. Implementar a funcionalidade.
3. Executar testes locais e validações.
4. Abrir Pull Request para `main`.
5. Revisar e integrar.
6. Realizar deploy controlado.

Não teremos uma branch `develop` nem um ambiente separado de homologação nesta primeira versão.

## 13. Roadmap de implementação

### Fase 00 — Preparação do projeto

- [x] Criar repositório GitHub.
- [ ] Criar estrutura inicial de pastas.
- [ ] Adicionar README.
- [ ] Criar `.gitignore`.
- [ ] Criar branch `main`.
- [ ] Definir convenções de commits.
- [ ] Preparar ambiente local no WSL Ubuntu.

### Fase 01 — Fundação GCP

- [ ] Criar projeto `palworld-cloud-2026`.
- [ ] Vincular billing.
- [ ] Configurar orçamento e alertas.
- [ ] Habilitar APIs necessárias.
- [ ] Definir região e zona.
- [ ] Consultar quotas.
- [ ] Configurar IAM e Service Accounts.

### Fase 02 — Terraform

- [ ] Preparar provider Google.
- [ ] Definir versões.
- [ ] Criar variáveis.
- [ ] Criar VPC.
- [ ] Criar subnet.
- [ ] Criar firewall rules.
- [ ] Criar Service Account.
- [ ] Criar VM Compute Engine.
- [ ] Criar Persistent Disk.
- [ ] Configurar outputs.
- [ ] Executar `terraform fmt`.
- [ ] Executar `terraform validate`.
- [ ] Executar `terraform plan`.
- [ ] Revisar custos.
- [ ] Executar `terraform apply`.

### Fase 03 — Linux e Compute Engine

- [ ] Conectar via SSH.
- [ ] Atualizar Ubuntu.
- [ ] Configurar usuários e permissões.
- [ ] Instalar dependências.
- [ ] Configurar disco persistente.
- [ ] Testar montagem e persistência.
- [ ] Testar start, stop e restart.
- [ ] Validar firewall e conectividade.

### Fase 04 — Docker e Palworld

- [ ] Instalar Docker Engine.
- [ ] Instalar Docker Compose.
- [ ] Preparar diretórios persistentes.
- [ ] Configurar `compose.yaml`.
- [ ] Implantar servidor dedicado.
- [ ] Configurar parâmetros iniciais.
- [ ] Validar logs.
- [ ] Testar conexão externa.
- [ ] Testar salvamento do mundo.
- [ ] Validar reinicialização automática do container.

### Fase 05 — Operação e scripts

- [ ] Criar script de inicialização.
- [ ] Criar script de encerramento.
- [ ] Criar script de atualização.
- [ ] Criar script de backup.
- [ ] Implementar encerramento gracioso.
- [ ] Validar comportamento após desligamento da VM.
- [ ] Validar recuperação do mundo.

### Fase 06 — Agendamento

- [ ] Habilitar Cloud Scheduler.
- [ ] Definir fuso horário `America/Sao_Paulo`.
- [ ] Implementar abertura de segunda a quinta.
- [ ] Implementar abertura de sexta a domingo.
- [ ] Implementar fechamentos após a meia-noite.
- [ ] Implementar aviso de encerramento.
- [ ] Implementar tolerância de 15 minutos.
- [ ] Integrar operações com Compute Engine.
- [ ] Testar execução e tentativas repetidas.
- [ ] Registrar histórico.

### Fase 07 — Backend Spring Boot

- [ ] Criar projeto Spring Boot.
- [ ] Configurar dependências.
- [ ] Configurar autenticação.
- [ ] Integrar Compute Engine API.
- [ ] Implementar consulta de estado da VM.
- [ ] Implementar inicialização e desligamento.
- [ ] Integrar REST API do Palworld.
- [ ] Implementar consulta de jogadores.
- [ ] Implementar gerenciamento de configurações.
- [ ] Implementar fluxo de encerramento.
- [ ] Implementar endpoints de agendamento.
- [ ] Preparar deploy no Cloud Run.

### Fase 08 — Notificações

- [ ] Definir canal de notificação.
- [ ] Implementar serviço de notificações.
- [ ] Notificar inicialização.
- [ ] Notificar servidor disponível.
- [ ] Notificar encerramento.
- [ ] Notificar falhas.
- [ ] Implementar avisos aos jogadores.
- [ ] Implementar histórico de eventos.
- [ ] Tratar falhas e duplicidade de envio.

### Fase 09 — Frontend React

- [ ] Criar aplicação React.
- [ ] Configurar TypeScript.
- [ ] Criar dashboard.
- [ ] Exibir status do servidor.
- [ ] Implementar controles da VM.
- [ ] Criar tela de agendamento.
- [ ] Criar gerenciamento de configurações.
- [ ] Criar consulta de jogadores.
- [ ] Criar tela de backups.
- [ ] Criar histórico de eventos.
- [ ] Integrar frontend com backend.

### Fase 10 — Backups e recuperação

- [ ] Criar bucket Cloud Storage.
- [ ] Configurar permissões.
- [ ] Implementar backup manual.
- [ ] Implementar backup automático.
- [ ] Configurar retenção.
- [ ] Testar restauração.
- [ ] Validar integridade dos arquivos.
- [ ] Documentar recuperação de desastre.

### Fase 11 — Observabilidade e segurança

- [ ] Configurar Cloud Logging.
- [ ] Configurar Cloud Monitoring.
- [ ] Criar dashboard de métricas.
- [ ] Criar alertas operacionais.
- [ ] Revisar IAM.
- [ ] Revisar firewall.
- [ ] Revisar exposição das APIs.
- [ ] Validar proteção dos segredos.
- [ ] Revisar custos reais.

### Fase 12 — CI/CD e finalização

- [ ] Configurar GitHub Actions.
- [ ] Automatizar testes do backend.
- [ ] Automatizar build do frontend.
- [ ] Automatizar validação Terraform.
- [ ] Definir processo de deploy.
- [ ] Documentar arquitetura final.
- [ ] Documentar procedimentos operacionais.
- [ ] Revisar README.
- [ ] Validar funcionamento completo.

## 14. Padrão de execução dos laboratórios

Cada fase será executada seguindo um padrão semelhante ao guia prático GCP ACE:

1. **Objetivo:** o que será construído.
2. **Pré-requisitos:** ferramentas, permissões e APIs.
3. **Implementação:** passo a passo.
4. **Testes:** validação do funcionamento.
5. **Troubleshooting:** identificação e correção de problemas.
6. **Custos:** recursos que podem gerar cobrança.
7. **Limpeza:** remoção de recursos temporários.
8. **Documentação:** registrar comandos, resultados e decisões técnicas.

Não avançaremos automaticamente para a próxima fase sem validar a anterior.

## 15. Referências oficiais

### Google Cloud

- [Google Cloud Documentation](https://cloud.google.com/docs)
- [Compute Engine](https://cloud.google.com/compute/docs)
- [Terraform Google Provider](https://registry.terraform.io/providers/hashicorp/google/latest/docs)
- [Cloud Scheduler](https://cloud.google.com/scheduler/docs)
- [Cloud Run](https://cloud.google.com/run/docs)
- [Cloud Storage](https://cloud.google.com/storage/docs)

### Palworld

- [Palworld Dedicated Server Guide](https://docs.palworldgame.com/)
- [Server Configuration](https://docs.palworldgame.com/settings-and-operation/configuration/)
- [REST API](https://docs.palworldgame.com/category/rest-api/)

### Desenvolvimento

- [Spring Boot](https://docs.spring.io/spring-boot/index.html)
- [React](https://react.dev/)
- [Docker](https://docs.docker.com/)

---

## 16. Status atual

**Etapa:** Planejamento concluído. Preparação do repositório pendente.

**Próxima atividade:** Fase 00 — Preparação do projeto.

A primeira entrega será a estrutura inicial do GitHub, seguida pela criação do projeto GCP exclusivo.

Nenhuma VM ou recurso de computação será criado antes da validação dos custos e do orçamento.

---

*Projeto desenvolvido como laboratório prático de Cloud Engineering, Infrastructure as Code, DevOps e desenvolvimento de aplicações administrativas.*
