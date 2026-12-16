# GigDownloader v2.0

![GigDownloader v2.0](thumbnail.png)

Download video and audio from YouTube, Facebook, Instagram, X, TikTok, and Threads with one command. GigDownloader runs on Windows, macOS, Linux, and Termux.

## Install

### Windows (PowerShell)

```powershell
irm https://raw.githubusercontent.com/xauusd25/GigDownloader/main/install.ps1 | iex
```

### macOS, Linux, and Termux

```bash
curl -fsSL https://raw.githubusercontent.com/xauusd25/GigDownloader/main/install.sh | bash
```

## Commands

```text
gig                         Start the interactive downloader
gig <URL>                   Start with a link already filled in
gig -o <folder>             Choose a base folder for GigVideos and GigAudios
gig --cookies <file>        Use cookies.txt for login-only posts
gig --check                 Check installed components
gig -V, --version           Show the version
gig -h, --help              Show all commands
gig -U, --update            Update GigDownloader
gig -rm, --remove           Uninstall GigDownloader
```

`gig -U` and `gig --update` detect the operating system and run the matching installer without showing the Update/Uninstall/Exit menu. `gig -rm` and `gig --remove` run the matching uninstall action.

## Download options

Choose the best available quality or select a specific resolution, from 8K down to the formats available for the video. You can also choose audio-only MP3 when FFmpeg is installed.

Downloads are saved in your system's Downloads folder:

- Video: `GigVideos`
- Audio: `GigAudios`

## Requirements

The installer sets up Python, FFmpeg, Deno, and the required downloader packages where needed. Use `gig --check` to review the current setup.

## Responsible use

GigDownloader is a personal-use tool built on yt-dlp. Download only content you have the right to download, and respect platform terms and copyright law.

## Credits

- [yt-dlp](https://github.com/yt-dlp/yt-dlp) — download engine
- [FFmpeg](https://ffmpeg.org/) — audio/video processing and merging

## License

MIT. See [LICENSE](LICENSE).
