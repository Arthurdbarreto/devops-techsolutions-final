# TechSolutions — Prática Integradora Final de DevOps

Faculdade Nova Roma — DevOps — Prof. Adilson da Silva
Equipe: **Arthur Barreto e Marcos Bino**
Valor: 10,0 pontos — Modalidade: dupla

A TechSolutions precisa entregar uma nova versão da aplicação web sem perder os registros armazenados e sem comprometer o serviço em produção. Este repositório demonstra o fluxo completo: código e Git → CI (testes e build) → Docker Hub (imagem por digest) → CD em HML → validação e aprovação → PROD simulada → observação e recuperação.

> A página Nginx é estática e **não consulta o banco**. O MySQL é demonstrado separadamente pelo phpMyAdmin no DEV. Não alegue que a página consulta o banco.

## Arquitetura da VM (Ubuntu 26.04)

| Ambiente | Projeto Compose | Porta na VM |
|---|---|---|
| DEV | `techsolutions-dev` | 8080 (app), 8081 (phpMyAdmin) |
| HML | `techsolutions-hml` | 8090 (app) |
| PROD simulada | `techsolutions-prod` | 8092 (app) |
| Observabilidade | `techsolutions-monitor` | 9090 (Prometheus), 3000 (Grafana) |
| MySQL DEV | rede interna do DEV | 3306 apenas entre serviços |

Use `127.0.0.1` nos mapeamentos publicados. Use o navegador **dentro da VM**; `localhost` no computador hospedeiro não é o `localhost` da VM.

Versões de referência (anote as reais instaladas na VM antes da entrega):

- Git: `git --version`
- Python: `python3 --version`
- Docker: `docker version`
- Docker Compose: `docker compose version`
- Docker Buildx: `docker buildx version`

## 1. Clone e configuração local dos secrets

```bash
git clone https://github.com/Arthurdbarreto/projeto-devops
cd projeto-devops
cp .env.example .env
mkdir -p secrets backups
chmod 700 secrets backups
```

Crie os arquivos de senha **localmente, sem exibi-los e sem commitá-los**:

```bash
# Digite uma senha forte em cada arquivo (sem echo da senha no terminal de demonstracao, se possivel use um editor)
# secrets/mysql_root.txt  -> senha do root do MySQL
# secrets/mysql_password.txt -> senha do usuario labuser
chmod 600 secrets/mysql_root.txt secrets/mysql_password.txt
git check-ignore .env secrets/mysql_root.txt
# deve imprimir os dois caminhos (ignorados pelo Git)
```

`.env.example` contém apenas variáveis não secretas (`MYSQL_DATABASE=empresa`, `MYSQL_USER=labuser`). O `.gitignore` bloqueia `.env`, `secrets/` e `backups/` (os dois arquivos SQL de exemplo em `backups/` são exceção explícita no `.gitignore`, para uso local na VM). O segredo local não é um cofre de produção; proteja o arquivo no host e não registre seu conteúdo em prints, logs ou no relatório.

## 2. Subir os ambientes

```bash
# DEV (app + MySQL + phpMyAdmin)
docker compose -p techsolutions-dev up -d --build
docker compose -p techsolutions-dev ps
curl -fsS http://127.0.0.1:8080/
# phpMyAdmin: http://127.0.0.1:8081 (usuario labuser)

# Observabilidade
docker compose -p techsolutions-monitor -f monitor/compose.monitor.yaml up -d
# Prometheus: http://127.0.0.1:9090/targets (alvo prometheus UP)
# Grafana: http://127.0.0.1:3000 (admin / admin — troque a senha no primeiro acesso)

# HML e PROD sao subidos somente por scripts/deploy.sh (secao 4), por digest.
```

## 3. Testes

```bash
python3 -m unittest discover -s tests -v
# O teste verifica se o marcador "Versão X.Y.Z" em app/index.html
# corresponde ao arquivo VERSION. Se divergir, o teste FALHA (e o CI tambem).
```

## 4. Publicar no Docker Hub por digest

Docker Hub: `arthurdbarreto`. Não reutilize tags já existentes. Não exponha o token.

```bash
export IMAGEM_AULA="docker.io/arthurdbarreto/techsolutions"
export VERSAO="2.0.0"
git rev-parse HEAD
python3 -m unittest discover -s tests -v
docker build -t "$IMAGEM_AULA:$VERSAO" .
bash scripts/testar_imagem.sh "$IMAGEM_AULA:$VERSAO"
docker login
docker push "$IMAGEM_AULA:$VERSAO"
docker image inspect "$IMAGEM_AULA:$VERSAO" --format '{{json .RepoDigests}}'
# Anote commit, tag e digest. A referencia de deploy e IMAGEM@sha256:...,
# copiada do resultado publicado — nunca a tag latest.
```

Versões usadas nesta entrega:

| Versão | Commit | Tag | Digest |
|---|---|---|---|
| 1.1.0 (base) | | | |
| 2.0.0 (nova) | | | |
| 2.1.0 (candidata inválida, só HML) | | | |

## 5. Deploy e promoção (mesma imagem, sem rebuild)

```bash
bash scripts/deploy.sh hml "$IMAGEM_AULA@DIGEST_BASE" 1.1.0
bash scripts/deploy.sh prod "$IMAGEM_AULA@DIGEST_BASE" 1.1.0
bash scripts/deploy.sh hml "$IMAGEM_AULA@DIGEST_NOVO" 2.0.0
curl -fsS http://127.0.0.1:8090/
curl -fsS http://127.0.0.1:8092/
# Apos aprovacao explicita da equipe/professor:
bash scripts/deploy.sh prod "$IMAGEM_AULA@DIGEST_NOVO" 2.0.0
```

Antes da promoção, PROD continua na versão base. Após a promoção, confira o **mesmo digest** nos dois ambientes e o conteúdo correto, não apenas HTTP 200. O `deploy.sh` faz smoke test e, se falhar, restaura o digest/versão anterior salvo em `.deploy-state-<ambiente>` e sai com erro.

CD automatizado: `.github/workflows/cd.yml` (workflow_dispatch, runner com label `cd-lab`). Se não houver runner local, execute o deploy local pelo script após a CI verde, registre a limitação e **não afirme** que o GitHub fez o deploy automaticamente.

## 6. Persistência, backup e restauração

No phpMyAdmin (`http://127.0.0.1:8081`, banco `empresa`), crie a tabela e o registro:

```sql
CREATE TABLE IF NOT EXISTS pedidos_lab (id INT PRIMARY KEY, descricao VARCHAR(100) NOT NULL);
INSERT INTO pedidos_lab VALUES (1, 'Pedido integrador');
SELECT * FROM pedidos_lab;
```

Recriação sem perder dados (anote o ID do container antes e depois):

```bash
docker compose -p techsolutions-dev ps -q mysql
docker compose -p techsolutions-dev down
docker compose -p techsolutions-dev up -d --build
docker compose -p techsolutions-dev ps -q mysql
# Repita o SELECT: o ID do container muda, o pedido permanece.
# NUNCA use down -v, volume rm nem limpeza global.
```

Backup/restore: exporte `pedidos_lab` para SQL pelo phpMyAdmin e salve em `backups/` na VM. Para restaurar em destino separado, importe `backups/pedidos_lab_recuperada.sql` (mesma estrutura, tabela `pedidos_lab_recuperada`) e compare:

```sql
SELECT * FROM pedidos_lab;
SELECT * FROM pedidos_lab_recuperada;
```

## 7. Observabilidade

- Prometheus: `http://127.0.0.1:9090/targets` — alvo `prometheus` UP; consulta `up{job="prometheus"}`.
- Grafana: `http://127.0.0.1:3000` — fonte `http://prometheus:9090`; painel Time series com `process_resident_memory_bytes{job="prometheus"}`.
- O painel mede o próprio Prometheus, não o Nginx. Desafio: sonda HTTP (ex.: Blackbox Exporter) para medir a disponibilidade real de HML — ver comentário em `monitor/prometheus.yml`.
- Diagnóstico: `docker logs --since 10m --timestamps <id-hml>`, `docker stats --no-stream <id-hml>`, `docker inspect --format '{{.State.Status}} {{.RestartCount}}' <id-hml>`. Um 404 é erro de aplicação/rota, não prova de que o serviço caiu; `running` e healthcheck não comprovam todos os comportamentos da aplicação.

## 8. Incidente e rollback

A candidata inválida `2.1.0` responde HTTP 200, mas não contém o marcador de versão esperado. Ela vai **somente para HML**, nunca para PROD. O `deploy.sh` rejeita no smoke test e restaura a versão anterior aceita (2.0.0). Veja o passo a passo em `ROTEIRO_EXECUCAO.md` (Etapas K–L).

## 9. Evidências E1–E6 (preencher na execução)

| Evidência | O que comprova | Registrado? |
|---|---|---|
| E1 | Histórico Git, link do PR, CI vermelha com causa e CI verde após correção; SHA aprovado | |
| E2 | Tabela commit/tag/digest; HML/PROD antes e depois; validação pós-deploy e autorização para promover | |
| E3 | Execução do workflow CD e digest recebido no destino, ou demonstração do script + justificativa da restrição | |
| E4 | IDs dos containers, volume identificado, consulta antes/depois, backup e restauração em destino separado | |
| E5 | Painel Grafana (intervalo e métrica), alvo UP, logs e diagnóstico de HTTP 404 | |
| E6 | Relatório do incidente: sintoma, horário, hipótese, comando, evidência, causa e ação corretiva; HML/PROD e banco conferidos | |

## 10. Questões de reflexão (respostas curtas)

1. **Por que Git, tag e digest não são equivalentes?** O commit identifica o código-fonte; a tag é um apelido mutável que pode ser movido ou republicado com outro conteúdo; o digest (`sha256:...`) identifica o conteúdo exato da imagem publicada e é imutável. Só o digest garante que HML e PROD rodam byte a byte a mesma imagem.
2. **O que diferencia CI, Continuous Delivery e Continuous Deployment?** CI integra e testa o código a cada mudança. Continuous Delivery deixa toda versão testada pronta para ir a produção, mas a promoção depende de aprovação humana/manual. Continuous Deployment promove automaticamente cada versão aprovada, sem intervenção humana.
3. **Que evidência separa um problema de infraestrutura de um erro de aplicação?** Infraestrutura: container parado, porta em conflito, `docker ps`/`inspect`/`ss` mostrando serviço fora do ar, erro de conexão. Aplicação: container `running` e saudável, mas HTTP 404/500, log da aplicação com erro, ou smoke test que não encontra o marcador de versão apesar do HTTP 200.
4. **Por que dados persistidos exigem backup e recuperação próprios?** Volume preserva os dados ao recriar o container, mas não protege contra exclusão do volume, corrupção, migração errada ou perda da VM. Rollback de imagem não restaura dados nem desfaz migrações de banco. Só backup testado, guardado fora do volume, com restore ensaiado, recupera os registros.
5. **Qual a diferença entre variável, secret e volume? Como proteger credenciais?** Variável (` .env`) é configuração não sensível e pode ser versionada como exemplo. Secret é credencial (senha/token): vai em arquivo local com permissão restrita, montado via Docker secrets, nunca no Git, nos logs ou no `docker inspect` publicado. Volume é armazenamento persistente (ex.: `/var/lib/mysql`), não é lugar de credencial. Em produção, use um cofre de segredos, não arquivos locais.

## 11. Encerramento

Preserve os volumes e o projeto até a avaliação. Pare apenas os serviços da equipe, se necessário. **Não remova volumes e não execute operações de limpeza global** (`down -v`, `volume rm`, `docker system prune`).
