# Build e atualização do ambiente local

URL: http://192.168.15.119/barbear-ia/

Use o projeto Compose `barbearia`, que possui os containers e o volume local existentes.
Compile primeiro e só aplique as imagens se o build terminar com sucesso:

```bash
docker compose -p barbearia -f docker-compose.local.yml build
# Execute o próximo comando somente após sucesso do build:
docker compose -p barbearia -f docker-compose.local.yml up -d --no-build --wait --wait-timeout 120
docker compose -p barbearia -f docker-compose.local.yml ps
```

Para atualizar somente a API, acrescente `barbear-ia-api` ao comando de build
e ao comando `up`. Não remova os volumes para corrigir problemas de build.

## Diagnóstico de 28/10/2026

- O frontend antigo ainda servia Barbear.IA. A atualização do Git não reconstrói
  as imagens nem substitui os containers automaticamente.
- A imagem da API em execução havia sido criada em 03/08/2026. Autenticar com
  sucesso comprova que essa imagem funciona, mas não que um novo build foi aplicado.
- O build completo falhou ao baixar camadas de `mcr.microsoft.com/dotnet/aspnet:10.0`
  (`connection reset by peer`). O restore também registrou timeouts no NuGet.
  A falha observada aconteceu antes da compilação da API; não valida essa compilação.
- O frontend foi atualizado separadamente, usando temporariamente uma cópia do
  Dockerfile em `/tmp` com a base `nginx:stable-alpine` já disponível no host.
  O Dockerfile versionado do frontend continua usando `nginx:alpine`.
- Postgres e Redis estavam parados, com política de reinício `no`. A API
  reiniciava repetidamente por falha ao resolver/conectar ao banco. Iniciar as
  dependências recuperou a API existente.

O Compose local passa a usar `restart: unless-stopped` também no banco e Redis.
O build da API usa cache persistente do BuildKit para pacotes NuGet, restore
sequencial e publish sem novo restore. `backend/.dockerignore` exclui `bin`/`obj`
do contexto. Essas medidas reduzem transferências; downloads ainda dependem da rede.

Na repetição com essas mudanças, o download da base .NET continuou registrando
`connection reset by peer`, inclusive após 947 segundos. O build de diagnóstico
foi interrompido sem aplicar nova imagem da API. O Compose foi validado e as
políticas de reinício foram aplicadas; `/health` da API existente retornou
`Healthy`. A compilação e o deploy de uma nova API ainda precisam ser validados
quando os downloads funcionarem.

Para confirmar a imagem aplicada, compare os IDs (não apenas a tag `latest`):

```bash
docker inspect barbear-ia-api --format '{{.Image}}'
docker image inspect barbearia-barbear-ia-api:latest --format '{{.Id}}'
docker exec barbear-ia-api curl -fsS http://127.0.0.1:8080/health
```
