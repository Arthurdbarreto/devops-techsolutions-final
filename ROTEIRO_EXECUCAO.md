# ROTEIRO DE EXECUÇÃO — Prática Integradora Final de DevOps (TechSolutions)

Equipe: Arthur Barreto e Marcos Bino — Faculdade Nova Roma, Prof. Adilson da Silva
Entrega: 2026-12-04 — VM Ubuntu 26.04 já pronta

> Leia tudo antes de começar. Anote commit, tag, digest, IDs de container, horários e prints em cada etapa. O professor avalia o processo e as decisões, não só os arquivos.
>
> AVISOS QUE NÃO PODEM SER ESQUECIDOS:
> - **Nunca** `docker compose down -v`, `docker volume rm` nem limpeza global (`docker system prune`). Isso apaga os dados.
> - **Nunca** commite `.env`, `secrets/` ou `backups/` com dados reais. Confira com `git check-ignore` e `git status` antes de cada push.
> - Use `127.0.0.1` nos mapeamentos e o navegador **dentro da VM**.
> - Deploy sempre por **digest** (`IMAGEM@sha256:...`), nunca `latest` e nunca tag solta na promoção.
> - Não publique a saída integral de `docker compose config` ou `docker inspect` se contiver valores confidenciais.

## Preparação (antes da Etapa A)

```bash
cd ~/infra-devops/projeto-devops
git --version; python3 --version; docker version; docker compose version; docker buildx version
dpkg --print-architecture; ss -ltnp; df -h
# Confira: espaco em disco, acesso ao GitHub e ao Docker Hub, portas 8080/8081/8090/8092/9090/3000 livres.
```

## Etapa A — Restaurar a base do projeto (DEV e CI)

1. Copie este projeto para a VM em `~/infra-devops/projeto-devops` e entre no repositório exclusivo da equipe no GitHub.
2. Configure os secrets locais (ver README, seção 1): `cp .env.example .env`, crie `secrets/mysql_root.txt` e `secrets/mysql_password.txt`, `chmod 700 secrets backups`, `chmod 600 secrets/*.txt`.
3. Rode:
   ```bash
   git status
   git log --oneline -5
   python3 -m unittest discover -s tests -v
   docker compose -p techsolutions-dev config -q
   docker compose -p techsolutions-dev up -d --build
   docker compose -p techsolutions-dev ps
   curl -fsS http://127.0.0.1:8080/
   ```
4. Anote: versões das ferramentas, saída do teste e print da página em 8080.
   - [ ] DEV no ar em 8080, phpMyAdmin em 8081

## Etapa B — Nova versão e teste negativo (E1)

5. Crie a branch de trabalho e confirme que a página já traz a versão nova:
   ```bash
   git switch -c release-2-0
   cat VERSION
   # deve ser 2.0.0; app/index.html deve conter "Versão 2.0.0" e os nomes da dupla
   ```
6. **Teste negativo (provoque a falha de propósito):** em uma branch de teste, altere o marcador da página para divergir de VERSION (ex.: mude `2.0.0` para `9.9.9` só no HTML), faça commit, envie a branch e abra um pull request. Acompanhe a CI: ela deve ficar **vermelha** com a causa identificada (teste de versão falhou).
   ```bash
   git switch -c teste-negativo
   # edite app/index.html: troque o marcador de versao
   git add app/index.html
   git commit -m "Teste negativo: divergencia proposital de versao"
   git push -u origin teste-negativo
   ```
   Anote: link do PR, link/horário da execução vermelha, mensagem de falha.
7. Corrija a divergência (volte o marcador para `2.0.0`), novo commit, CI **verde**, integre à `main`. Não desabilite testes.
   ```bash
   git switch release-2-0
   # corrija app/index.html e VERSION para 2.0.0
   git add app/index.html VERSION
   git commit -m "Prepara nova versao 2.0.0"
   git push -u origin release-2-0
   git switch main
   git merge release-2-0
   git push origin main
   git rev-parse HEAD
   ```
   Anote: **SHA aprovado:** ______________ . Explique no relatório a diferença entre CI e deploy (CI testa e constrói; deploy leva o artefato aprovado ao ambiente).
   - [ ] E1: PR, CI vermelha + causa, CI verde, SHA aprovado

## Etapa C — Publicar duas versões identificáveis (E2)

8. Docker Hub: `arthurdbarreto`. Use a versão base **1.1.0** (construa a partir do commit da versão base, se necessário) e a nova **2.0.0**. Não reutilize tags já existentes.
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
   ```
9. Repita o build/push para a versão base 1.1.0 a partir do commit correspondente e anote os dois digests.
   - [ ] Tabela commit / tag / digest — 1.1.0: commit ____ tag ____ digest ____
   - [ ] Tabela commit / tag / digest — 2.0.0: commit ____ tag ____ digest ____

## Etapa D — Implantar e promover a mesma imagem (E2)

10. Registre a versão base aprovada em HML e PROD **antes** de atualizar HML:
    ```bash
    bash scripts/deploy.sh hml "$IMAGEM_AULA@DIGEST_BASE" 1.1.0
    bash scripts/deploy.sh prod "$IMAGEM_AULA@DIGEST_BASE" 1.1.0
    curl -fsS http://127.0.0.1:8090/
    curl -fsS http://127.0.0.1:8092/
    ```
11. Atualize só HML para a nova versão e confira que PROD continua na base:
    ```bash
    bash scripts/deploy.sh hml "$IMAGEM_AULA@DIGEST_NOVO" 2.0.0
    curl -fsS http://127.0.0.1:8090/   # deve mostrar Versão 2.0.0
    curl -fsS http://127.0.0.1:8092/   # deve continuar Versão 1.1.0
    ```
12. Após **aprovação explícita** da equipe/professor, promova a mesma imagem (mesmo digest, sem rebuild) para PROD:
    ```bash
    bash scripts/deploy.sh prod "$IMAGEM_AULA@DIGEST_NOVO" 2.0.0
    curl -fsS http://127.0.0.1:8090/
    curl -fsS http://127.0.0.1:8092/
    ```
    Confira o mesmo digest nos dois ambientes e o conteúdo correto, não apenas HTTP 200.
    - [ ] E2: HML/PROD antes e depois, validação pós-deploy, autorização para promover anotada

## Etapa E — CD por pipeline (E3)

13. Configure no GitHub os secrets `DOCKERHUB_USERNAME` e `DOCKERHUB_TOKEN` e os ambientes `hml` e `prod` (quando disponíveis). Na VM de destino, tenha um runner autorizado com label `cd-lab` e acesso ao Docker.
14. Execute o workflow `CD` por `workflow_dispatch` com ambiente `hml`, o digest aprovado e a versão `2.0.0`. Ele faz testes, baixa a imagem por digest, smoke test e deploy em HML. A promoção para PROD usa o mesmo digest, sem reconstruir.
15. Se a infraestrutura não permitir runner local: execute o deploy local pelo script após a CI verde, registre essa limitação no relatório e **não afirme** que o GitHub fez o deploy automaticamente.
    - [ ] E3: link/horário da execução do workflow e digest recebido no destino (ou justificativa da restrição)
    - [ ] No relatório: diferença entre Continuous Delivery e Continuous Deployment

## Etapa F — Volumes, variáveis e secrets

16. Confira no `compose.yaml`: volume nomeado `mysql_data` em `/var/lib/mysql`, secrets montados (`MYSQL_ROOT_PASSWORD_FILE` e `MYSQL_PASSWORD_FILE`), variáveis não secretas via `.env` (`MYSQL_DATABASE`, `MYSQL_USER`). Só `.env.example` vai para o Git.
    ```bash
    git check-ignore .env secrets/mysql_root.txt
    docker compose -p techsolutions-dev config -q
    docker compose -p techsolutions-dev up -d --build
    docker compose -p techsolutions-dev ps
    ```
    Lembrete: um `.env` alterado não redefine automaticamente usuários de um banco já inicializado.
    - [ ] `git check-ignore` confirma .env e secrets ignorados

## Etapa G — Comprovar persistência (E4)

17. No phpMyAdmin (`http://127.0.0.1:8081`, usuário labuser, banco `empresa`):
    ```sql
    CREATE TABLE IF NOT EXISTS pedidos_lab (id INT PRIMARY KEY, descricao VARCHAR(100) NOT NULL);
    INSERT INTO pedidos_lab VALUES (1, 'Pedido integrador');
    SELECT * FROM pedidos_lab;
    ```
    Se a chave 1 já existir, use outro identificador ou consulte o registro existente. Anote o identificador e capture a consulta.
18. Recrie os containers **sem excluir volumes** e anote o ID do container MySQL antes e depois:
    ```bash
    docker compose -p techsolutions-dev ps -q mysql   # ID antes: ______________
    docker compose -p techsolutions-dev down
    docker compose -p techsolutions-dev up -d --build
    docker compose -p techsolutions-dev ps
    docker compose -p techsolutions-dev ps -q mysql   # ID depois: ______________ (deve mudar)
    ```
19. Aguarde o MySQL ficar saudável e repita o SELECT no phpMyAdmin: o pedido precisa permanecer.
    - [ ] E4 (parte 1): IDs antes/depois, volume identificado, SELECT antes/depois

## Etapa H — Backup e restauração (E4)

20. Exporte `pedidos_lab` para SQL pelo phpMyAdmin (estrutura e dados) e salve em `backups/` na VM.
21. Importe a cópia adaptada `backups/pedidos_lab_recuperada.sql` (tabela `pedidos_lab_recuperada`) no banco DEV. Revise o SQL antes: não pode haver `DROP DATABASE` nem `DROP TABLE`, e não sobrescreva a tabela original.
22. Compare:
    ```sql
    SELECT * FROM pedidos_lab;
    SELECT * FROM pedidos_lab_recuperada;
    ```
    Guarde o backup em local protegido, separado da pasta versionada.
    - [ ] E4 (parte 2): backup salvo, restauração em destino separado comprovada

## Etapa I — Diagnóstico da aplicação (E5)

23. Com HML e PROD funcionando, faça uma solicitação válida e uma para rota inexistente em HML. Anote horário, CPU, memória, códigos 200/404 e as linhas de log correspondentes.
    ```bash
    curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8090/
    curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8090/rota-inexistente
    docker ps --filter label=com.docker.compose.project=techsolutions-hml
    # Substitua ID_HML pelo ID do container app de HML:
    docker stats --no-stream ID_HML
    docker logs --since 10m --timestamps ID_HML
    docker inspect --format '{{.State.Status}} {{.RestartCount}}' ID_HML
    ```
    - [ ] Horário: ______ CPU: ______ Memória: ______ 200/404 e logs anotados

## Etapa J — Prometheus e Grafana (E5)

24. Suba a observabilidade e confira o alvo e o painel:
    ```bash
    docker compose -p techsolutions-monitor -f monitor/compose.monitor.yaml config -q
    docker compose -p techsolutions-monitor -f monitor/compose.monitor.yaml up -d
    ```
25. Em `http://127.0.0.1:9090/targets`, confirme o alvo `prometheus` como UP. Consulte `up{job="prometheus"}`.
26. No Grafana (`http://127.0.0.1:3000`), configure a fonte `http://prometheus:9090`, troque a senha inicial e crie um painel Time series com `process_resident_memory_bytes{job="prometheus"}`. Anote o intervalo de tempo do painel.
27. Desafio: proponha a sonda HTTP (Blackbox Exporter) para HML — métrica, limiar, duração e ação (ver comentário em `monitor/prometheus.yml`).
    - [ ] E5: painel (intervalo + métrica), alvo UP, logs e diagnóstico do 404; no relatório, diferencie logs, métricas e traces

## Etapa K — Candidata inválida em homologação (E6)

28. Com 2.0.0 aprovada em PROD e HML, crie a candidata defeituosa em contexto temporário exclusivo. Não altere a versão válida nem o pipeline real. Não promova para PROD.
    ```bash
    CONTEXTO_FALHA="$(mktemp -d)"
    mkdir -p "$CONTEXTO_FALHA/app"
    printf '<h1>TechSolutions</h1><p>Pagina incorreta</p>\n' > "$CONTEXTO_FALHA/app/index.html"
    cp Dockerfile "$CONTEXTO_FALHA/Dockerfile"
    docker build -t "$IMAGEM_AULA:lab-falha-2.1.0" "$CONTEXTO_FALHA"
    docker push "$IMAGEM_AULA:lab-falha-2.1.0"
    # Anote o digest da candidata: DIGEST_FALHA = ______________
    bash scripts/deploy.sh hml "$IMAGEM_AULA@DIGEST_FALHA" 2.1.0
    echo "Codigo de saida: $?"
    curl -fsS http://127.0.0.1:8090/
    curl -fsS http://127.0.0.1:8092/
    ```
29. O esperado: smoke test rejeita a candidata (código de saída não zero), o script restaura o digest/versão anterior, HML volta a mostrar **Versão 2.0.0** e PROD permanece estável.
    - [ ] E6 (parte 1): código de saída não zero, mensagem de rollback, retorno do marcador 2.0.0 em HML

## Etapa L — Diagnóstico adicional (E6)

30. O professor escolhe outro incidente reversível (porta de HML em conflito, app parado, tag inexistente ou Compose inválido). Identifique a causa com `ps -a`, logs, `inspect`, `ss` e `config -q`. Corrija somente o recurso da equipe. Não crie falhas que apaguem dados.
31. Preencha o relatório do incidente: sintoma, horário, hipótese, comando utilizado, evidência, causa e ação corretiva. Confirme HML/PROD novamente e os dados do banco. No relatório, compare rollback, `git revert` e correção adiante, e explique quando blue-green ou canary seriam úteis.
    - [ ] E6 (parte 2): relatório do incidente completo

## Entrega e demonstração (encerramento)

32. Monte o relatório breve com os nomes dos dois integrantes, versões das ferramentas, arquitetura da VM, evidências E1–E6 e as respostas às questões de reflexão (já rascunhadas no README, seção 10 — revise com os dados reais).
33. Confira que o repositório não contém senha, token, dump com dados sensíveis ou estado privado: `git status`, `git log --oneline -5`, `git check-ignore .env secrets/mysql_root.txt`.
34. Leve a VM preparada ou exporte-a para o VirtualBox, se permitido. Preserve os volumes e o projeto até a avaliação. Pare apenas os serviços da equipe, se necessário. Não remova volumes nem execute limpeza global.
    - [ ] Relatório entregue | [ ] Repositório conferido | [ ] VM preservada
