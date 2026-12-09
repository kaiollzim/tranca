<p align="center">
  <img src="docs/media/icon.png" width="112" alt="Ícone do Tranca">
</p>

<h1 align="center">Tranca</h1>

<p align="center">
  Bloqueador de sites nativo pra macOS, feito pra conter vícios e distrações. Tem um mascote, o Tico, que reage ao que você faz.
  <br>
  <sub>Swift · SwiftUI · um daemon root · sem projeto do Xcode, sem dependências</sub>
</p>

<p align="center">
  <a href="README.md">Read in English</a>
</p>

<p align="center">
  <img src="docs/media/home.png" width="860" alt="Tela inicial do Tranca: 25 dias protegido, sequência atual, cota de distração e números do dia">
</p>

<p align="center">
  <img src="docs/media/unlock.gif" width="720" alt="Pedindo 10 minutos de Instagram e desistindo durante a espera de 2 minutos">
</p>

## Dois tipos de bloqueio

| | Vício (apostas, adulto…) | Distração (Instagram, YouTube…) |
|---|---|---|
| Quando tranca | Sempre, 24h, sem prazo | Em horários ou por um tempo |
| Liberar um pouco | Não existe | Motivo + 2 min de espera, dentro da cota diária |
| Tirar um site | Pedido + 72 h de espera + frase (cancelável) | Livre quando a lista não está trancada |
| Quebrar | O Tico se machuca, a sequência zera; recorde e total ficam | Gasta cota e aparece no relatório |

## Como funciona por dentro

- **Guardião** (`trancad`): daemon que roda como root via launchd (`com.tranca.guardian`).
  - Escreve uma seção marcada no `/etc/hosts` apontando os sites pra `127.77.0.1` e desfaz qualquer edição manual em até 2 s.
  - Escuta em `127.77.0.1:80/443` só pra ler o nome do site (SNI) e contar a tentativa como "impulso resistido".
  - Fecha os servidores de DNS criptografado (DoH) por nome no hosts e por IP no firewall (`pf`, âncora `com.apple/250.Tranca`), pra Chrome/Firefox não driblarem o hosts.
  - Fecha `mask.icloud.com`, o que desliga a Retransmissão Privada do iCloud enquanto houver bloqueio (ela ignora o hosts no Safari).
  - Todas as esperas (sessões, 2 min, 72 h) contam por relógio monotônico. Adiantar a hora do Mac não adianta nada.
  - Parar o guardião **não** libera nada: o hosts fica como está.
  - Estado em `/Library/Application Support/Tranca/state.json`; log em `/Library/Logs/Tranca/guardian.log`.
- **App** (`Tranca.app`): SwiftUI, janela + barra de menu. Só faz pedidos; quem decide é o guardião.
  - Mede o tempo em cada site de distração lendo a aba ativa do navegador da frente (Safari, Chrome, Arc, Dia, Brave, Edge, Vivaldi, Opera e as versões beta) a cada 2 s, só enquanto você mexe no computador. O macOS pede permissão de Automação uma vez por navegador.
  - Uma liberação de distração só fica aberta enquanto o app está vivo mandando batimentos.

## Idiomas e pacotes de sites

<p align="center">
  <img src="docs/media/onboarding.gif" width="720" alt="Onboarding trocando entre português, japonês e inglês">
</p>

- 10 idiomas: português, inglês, espanhol, chinês, hindi, árabe (da direita pra esquerda), francês, russo, japonês e alemão. Troca na hora, pelo seletor no rodapé da barra lateral.
- Os textos ficam em `scripts/l10n/strings.py`. Depois de editar, rode `python3 scripts/l10n/gen.py`.
- Erros do guardião e a frase de remoção ficam em `Sources/TrancaCore/CoreText.swift` (o guardião valida a frase no idioma escolhido).
- Não existe escolha de país: o idioma define os pacotes, montados com a pesquisa de 16 países (BR, PT, US, GB, IN, ES, MX, AR, CO, FR, DE, RU, JP, CN, SA, EG).
  - Vício (apostas e adulto): junta todos os países do idioma, o país da região do Mac e a lista global. Exemplo: espanhol tranca as apostas de ES, MX, AR e CO.
  - Distração (redes, vídeos, notícias, compras, jogos): um país só, o da região do Mac se ele fala o idioma, senão o primeiro do idioma.
  - A tabela de idiomas → países fica em `Presets.languageCountries` (`Sources/TrancaCore/Domains.swift`).
- A pesquisa fica em `Data/packs/*.json` (fontes no campo `_notes`). Depois de editar, rode `python3 scripts/packs/gen.py`. Sites de mensagens e portais inteiros (Discord, Telegram, LINE, Yahoo Japan, QQ…) ficam de fora de propósito.

## Ícones

Os 34 ícones foram desenhados numa grade de 24 pontos e viram `Path` do SwiftUI. A fonte fica em `Design/icons/icons.json`. Depois de editar, rode `python3 scripts/icons/gen_swift.py`.

## Compilar

Precisa só do Command Line Tools (não precisa de Xcode). Os scripts chamam `swiftc` direto, sem SwiftPM.

```bash
./scripts/test.sh          # testes do núcleo (regras, cota, 72 h, hosts)
./scripts/make-icon.sh     # gera o ícone (uma vez)
./scripts/build.sh         # gera build/Tranca.app
```

Depois copie `build/Tranca.app` pra `/Applications` e abra. Na primeira vez ele pede a senha de administrador pra instalar o guardião.

O build assina localmente (ad-hoc). Pra usar um certificado seu: `SIGN_IDENTITY="Nome do certificado" ./scripts/build.sh`. Com assinatura ad-hoc o macOS pede de novo a permissão de Automação depois de cada build novo.

## Testar sem instalar nada

```bash
./build/trancad --dev /tmp/trd &
TRANCA_SOCKET=/tmp/trd/tranca.sock ./build/Tranca.app/Contents/MacOS/Tranca
```

No modo `--dev` o guardião escreve em `/tmp/trd/hosts` e não mexe no sistema. Pra subir com 24 dias de dados de exemplo, rode `python3 scripts/dev/seed.py` no lugar da primeira linha.

## Privacidade

Tudo fica no seu Mac. O Tranca lê só o endereço da aba da frente, nunca o conteúdo da página nem o que você digita, e não manda nada pela rede.

## Autor

Feito por [Kaio Lucas](https://github.com/kaiollzim).
