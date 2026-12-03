# Site Cartinha

Site responsivo do Cartinha com mapa Mapbox, localização automática da cidade, rotas públicas reais, login, envio e caixa de entrada.

## Abrir localmente

Na raiz do projeto, execute `python -m http.server 8000 --directory site` e acesse `http://localhost:8000`. Em ambiente local, o site conecta por padrão ao backend em `http://127.0.0.1:8080`.

Ao abrir a tela Mapa, o navegador pede acesso à localização para consultar a cidade no Mapbox e centralizar o mapa. Essa consulta usa as coordenadas só para resolver o nome e centro da cidade; não grava o ponto no perfil. A opção manual permite pesquisar uma cidade.

## Contas e entregas

Crie uma conta ou entre em Ajustes. Para enviar ou receber entregas, marque o consentimento de localização e salve o ponto. O backend criptografa as coordenadas e permite removê-las pelo mesmo painel. O envio é anônimo e usa a rota real do Mapbox. A caixa de entrada consulta as mensagens da conta conectada.

O site não exibe dados de exemplo. Se não houver mensagens ou entregas reais, as listas ficam vazias.

## Integração Mapbox

`GET /api/v1/map/config` retorna o token público Mapbox (`pk.`) configurado no servidor; tokens secretos não são expostos. O site usa Mapbox GL JS 3.36 e Geocoding API v6 para mapas de ruas, busca de cidades e localização reversa. Em hospedagem, configure a origem do site em `ALLOWED_ORIGINS` no backend.
