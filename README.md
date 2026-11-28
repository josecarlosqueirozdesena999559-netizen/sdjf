# CARTINHA para iOS

Protótipo nativo em SwiftUI, direcionado a iOS 17 ou superior. Abra `Cartinha.xcodeproj` no Xcode e execute no simulador ou em um iPhone.

## O que já está pronto

- Identidade em branco e verde-esmeralda, marca de envelope vetorial, ícone de app e avatares ilustrados.
- Navegação nativa entre Início, Mapa, Cartinhas e Ajustes.
- Tela Minhas cartinhas com mensagens anônimas recebidas, filtros, leitura e prévia pronta para Stories.
- Compartilhamento direto do cartão para o compositor do Instagram Stories via esquema nativo do iOS.
- Link pessoal com copiar e compartilhar, indicadores de atividade, composição e leitura de cartinhas.
- Mapa MapKit com estilos claro e imagem, recenter, rotas de caminhada demonstrativas e fallback visual quando o serviço de direções não responde.
- Controles de privacidade e notificações na interface.

As rotas e mensagens são dados demonstrativos locais. O mapa calcula percursos de demonstração pelas ruas usando MapKit e exibe somente as regiões aproximadas cadastradas no protótipo; não há localização de usuários, entrega real, autenticação, armazenamento remoto, notificações push ou sincronização conectados. Esses serviços precisam ser integrados antes de uso em produção.

## Instagram Stories

O compartilhamento não usa Graph API nem requer token. Para abrir diretamente o compositor de Stories, crie um app no Meta for Developers, configure o Facebook App ID no build setting `FACEBOOK_APP_ID` do Xcode e instale o Instagram no aparelho. Sem esse ID, o app mostra a prévia e oferece o compartilhamento padrão do iOS.

## Backend Docker

O backend está em `backend/` e usa Node.js, PostgreSQL/PostGIS, WebSocket e Mapbox Directions. O arquivo `.env` local está ignorado pelo Git e contém a chave Mapbox fornecida e segredos gerados para desenvolvimento. Não compartilhe esse arquivo. Para outro ambiente, use `.env.example` como modelo e gere novos segredos.

```powershell
docker compose up -d --build
docker compose logs -f api
```

A API fica em `http://localhost:8080`; `GET /healthz` verifica a conexão com o banco. O app iOS do simulador lê o mapa público de `GET /api/v1/map/public` e acompanha atualizações em `ws://localhost:8080/ws/map`. Em iPhone físico, altere `CartinhaAPIBaseURL` em `Cartinha/Info.plist` para o endereço HTTPS público ou o IP local da máquina.

Fluxo inicial: registre remetente e destinatário em `/api/v1/auth/register`; em cada conta, envie `PUT /api/v1/me/location` com latitude, longitude e consentimento explícito; então envie `POST /api/v1/messages` autenticado. O conteúdo da mensagem e coordenadas são criptografados no backend. O mapa público recebe apenas uma linha de rua com os extremos cortados, rótulos aproximados de cidade/estado, estado da jornada e progresso. As rotas locais animam entre 60 e 90 segundos; outras cidades no mesmo estado, entre 90 e 150; viagens entre estados, até 180 segundos.

`MAPBOX_ACCESS_TOKEN` é usado somente no servidor para Directions e geocodificação. O Mapbox Directions devolve geometria completa de rota em GeoJSON, que o backend usa para desenhar o caminho nas ruas; o trajeto privado completo permanece em memória e a geometria pública é recortada antes de ser gravada no PostGIS. [Referência da Directions API](https://docs.mapbox.com/api/navigation/directions/).

O serviço está configurado para desenvolvimento local. Antes de produção, configure TLS, limites de uso e billing do Mapbox, origens CORS explícitas, gestão/rotação de segredos, backups e observabilidade; implemente refresh de sessão, CAPTCHA/moderação, links de acompanhamento assinados e políticas de retenção/exclusão.
