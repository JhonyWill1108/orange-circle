<p align="center"><img src="docs/media/app-icon.png" width="128" alt="Ícone do Orange Circle: um anel de pétalas laranja"></p>

# Orange Circle

**Converta arquivos no Mac sem sair do Finder.** Fica na barra de menus e roda tudo no próprio Mac: sem conta, sem envio de arquivos e sem coleta de dados. A única consulta à internet é ao GitHub, uma vez por dia, para avisar de versão nova; dá para desligar nos Ajustes.

| Converter | Ferramentas | Ações |
| --- | --- | --- |
| ![Roda de formatos com MP4 escolhido](docs/media/roda-convert.png) | ![Roda de ferramentas com Comprimir escolhido](docs/media/roda-tools.png) | ![Roda de ações com Fixar escolhido](docs/media/roda-actions.png) |

## Instalar

1. Baixe o arquivo `.dmg` em [Releases](https://github.com/JhonyWill1108/orange-circle/releases/latest) e abra.
2. Arraste o **Orange Circle** para **Aplicativos** e abra o app.
3. O app não é notarizado pela Apple, então o macOS bloqueia a primeira abertura. Libere em **Ajustes do Sistema → Privacidade e Segurança → Abrir Mesmo Assim**.

Precisa do macOS 14 ou mais novo, em Mac com Apple Silicon ou Intel. Não há versão para Windows.

## Como usar

- **Arrastando:** arraste um arquivo, toque em Z e solte no formato. X abre as ferramentas e C abre as ações.
- **Sem arrastar:** selecione no Finder, aperte ⌥⌘C e clique no formato. O macOS pede acesso ao Finder na primeira vez.
- **Teclado:** 1 a 9 escolhe direto; setas e Return também. Esc cancela.
- **Menu:** mostra as conversões recentes e tem o botão Pausar.

O atalho ⌥⌘C só vale com o Finder na frente e substitui o "Copiar como Nome do Caminho". Dá para desligar nos Ajustes.

As teclas Z, X e C e o atalho ⌥⌘C podem ser trocados em **Ajustes**: clique na tecla e aperte a nova.

## Pronto para redes

Na roda de ferramentas de um vídeo, **Redes** cria um MP4 em 9:16, 4:5 ou 16:9, com o volume em −14 LUFS. No fim, o painel mostra o tamanho, o fps, o volume e o pico medidos no arquivo pronto. Precisa do ffmpeg.

## Para quem grava e edita

| Ferramenta | O que faz |
| --- | --- |
| **Legenda** | Transforma a fala em `.srt`, com o Whisper instalado no Mac. Precisa do `whisper-cpp` e de um modelo `ggml-….bin`, ou do `mlx_whisper` com o large-v3-turbo já baixado |
| **Capturas** | Junta os quadros do vídeo numa imagem, cada um com o seu tempo |
| **Proxy** | Cria a cópia leve na pasta `Proxy`, com o mesmo nome e timecode. Com LUT, cria uma prévia já com cor |
| **Marca** | Coloca o seu logo em fotos e vídeos |
| **Sem fundo** | Tira o fundo da foto e salva em PNG transparente |

A qualidade da conversão de vídeo fica em **Ajustes → Resultado**.

## Formatos

| Tipo | Entrada | Saída |
| --- | --- | --- |
| Imagem | JPG PNG WebP HEIC TIFF AVIF BMP SVG e RAW | JPG PNG WebP HEIC TIFF AVIF BMP PDF |
| Vídeo | MP4 MOV MKV WebM AVI WMV GIF M4V e outros | MP4 MOV MKV WebM AVI WMV GIF MP3 |
| Áudio | MP3 M4A WAV FLAC OGG Opus AIFF WMA AAC | MP3 M4A WAV FLAC OGG Opus AIFF WMA |
| PDF | PDF | DOCX PPTX\* XLSX\* JPG PNG EPUB TXT MD HTML RTF |
| Documento | DOCX DOC\* Pages MD TXT RTF HTML ODT\* | PDF DOCX MD TXT EPUB HTML RTF |
| Slides | PPTX\* PPT\* ODP\* | PDF JPG PNG |
| Planilha | XLSX ODS CSV TSV XLS\* | XLSX ODS CSV TSV PDF |
| Legenda | SRT VTT | SRT VTT TXT |
| Compactado | ZIP TAR GZ BZ2 XZ RAR† 7z† | Extrair ZIP TAR GZIP |

\* precisa do LibreOffice · † precisa do `unar`

**Vídeo e áudio sem ffmpeg:** MP4, MOV, M4A, WAV, AIFF e FLAC, quando o macOS consegue ler o arquivo. De MOV para MP4 (ou o contrário), com H.264 ou HEVC e áudio AAC, o app só troca a embalagem: é rápido e não perde qualidade. Os outros formatos e as ferramentas de vídeo e áudio usam o ffmpeg.

```sh
brew install ffmpeg webp unar
```

## Compilar

Precisa do macOS 14 ou mais novo e das Ferramentas de Linha de Comando da Apple. Não precisa do Xcode.

```sh
scripts/build.sh        # cria build/Orange Circle.app
scripts/smoke-test.sh   # testa as conversões
scripts/make-dmg.sh     # cria o instalador
```

Quem usa o Xcode pode gerar o projeto com `xcodegen generate`. O app não é notarizado pela Apple.

## Créditos e licença

Feito a partir do [Orange](https://github.com/1mshy/orange), de 1mshy e colaboradores, sob a [licença MIT](LICENSE). As notas técnicas do projeto original estão em [docs/REVERSE-ENGINEERING.md](docs/REVERSE-ENGINEERING.md).
