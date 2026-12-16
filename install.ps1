# =====================================================================
#  GigDownloader - Windows installer (PowerShell 5.1+ or PowerShell 7)
# =====================================================================
#  Install / update (paste into PowerShell):
#      irm https://raw.githubusercontent.com/xauusd25/GigDownloader/main/install.ps1 | iex
#
#  Uninstall:
#      $env:GIG_ACTION = 'uninstall'; irm https://raw.githubusercontent.com/xauusd25/GigDownloader/main/install.ps1 | iex
#
#  No admin rights needed. Python, ffmpeg and Deno are installed for you.
#  Running the downloaded file instead?  powershell -ExecutionPolicy Bypass -File .\install.ps1
#  (This file is plain ASCII on purpose, so it works in every PowerShell.)
# =====================================================================

& {
    param([string]$ActionArg)

    $ErrorActionPreference = 'Stop'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    } catch { }

    # ------------------------------ Settings ------------------------------
    $Repo    = 'xauusd25/GigDownloader'
    $AppZip  = "https://github.com/$Repo/archive/refs/heads/main.zip"
    $ConfDir = Join-Path $HOME '.gigdownloader'
    $BinDir  = Join-Path $ConfDir 'bin'        # Deno lives here (cookies etc. stay in $ConfDir)

    $Action = 'install'
    switch -Regex (([string]$ActionArg).ToLower()) {
        '^(uninstall|--uninstall|remove)$' { $Action = 'uninstall' }
        '^(update|--update)$'              { $Action = 'update' }
    }

    # uv puts itself in ~\.local\bin (older versions: ~\.cargo\bin)
    $env:Path = (Join-Path $HOME '.local\bin') + ';' + (Join-Path $HOME '.cargo\bin') + ';' + $env:Path

    # Progress state shared with the helper functions
    $St = @{ Step = 0; Total = 1; Rc = ''; Notes = (New-Object System.Collections.ArrayList) }

    function U([int]$Code) { return [string][char]$Code }

    $esc = U 27
    $N = ''; $R = ''; $G = ''; $Y = ''; $C = ''; $W = ''; $GRAY = ''; $LAV = ''; $SHADOW = ''; $TEAL = ''

    $CHK    = U 0x2714
    $CROSS  = U 0x2718
    $WARN   = U 0x26A0
    $DOT    = U 0x25CF
    $ARROW  = U 0x25B8
    $PLAY   = U 0x25B6
    $RULE   = U 0x2501
    $VBAR   = U 0x2503
    $TOPL   = U 0x250F
    $BOTL   = U 0x2517
    $BLOCK  = U 0x2588

    # GIG logo: '#' = full block, a..f = box-drawing pieces
    $LogoEnc = @(
        ' ######a ##a ######a '
        '##bccccf ##d##bccccf '
        '##d  ###a##d##d  ###a'
        '##d   ##d##d##d   ##d'
        'e######bf##de######bf'
        ' ecccccf ecf ecccccf '
    )
    $Map = @{ '#' = (U 0x2588); 'a' = (U 0x2557); 'b' = (U 0x2554); 'c' = (U 0x2550); 'd' = (U 0x2551); 'e' = (U 0x255A); 'f' = (U 0x255D) }

    # ------------------------------ Helpers -------------------------------
    function Expand-Logo([string]$Line) {
        $sb = New-Object System.Text.StringBuilder
        foreach ($ch in $Line.ToCharArray()) {
            $k = [string]$ch
            if ($Map.ContainsKey($k)) { [void]$sb.Append($Map[$k]) } else { [void]$sb.Append($k) }
        }
        return $sb.ToString()
    }

    function Get-Cols {
        try {
            $w = $Host.UI.RawUI.WindowSize.Width
            if ($w -gt 0) { return [int]$w }
        } catch { }
        return 80
    }

    function Show-Rule([int]$Width, [string]$Color) {
        Write-Host ($Color + ($RULE * $Width) + $N)
    }

    function Show-Header {
        try {
            if (-not [Console]::IsOutputRedirected) {
                if ($env:WT_SESSION) {
                    [Console]::Write("${esc}[3J${esc}[2J${esc}[H")
                } else {
                    Clear-Host
                }
            }
        } catch { try { Clear-Host } catch { } }
        foreach ($l in $LogoEnc) { Write-Host (Expand-Logo $l) }
        Write-Host 'GigDownloader Installer'
        Write-Host ''
    }

    function Show-Box([string]$Title, [string[]]$Lines, [string]$Color) {
        Write-Host (' ' + $Color + $VBAR + ' ' + $WARN + ' ' + $Title + $N)
        Write-Host (' ' + $Color + $VBAR + $N)
        foreach ($l in $Lines) { Write-Host (' ' + $Color + $VBAR + $N + ' ' + $l) }
        Write-Host ''
    }

    function Set-InstallerProgress([string]$Msg, [int]$Percent) {
        Write-Progress -Activity 'GigDownloader Installer' -Status $Msg -PercentComplete $Percent
    }

    function Show-Done([string]$Msg) {
        $St.Step++
        $pct = [int][Math]::Floor($St.Step * 100 / $St.Total)
        Set-InstallerProgress $Msg $pct
    }

    function Show-Skip([string]$Msg) {
        $St.Step++
        $pct = [int][Math]::Floor($St.Step * 100 / $St.Total)
        Set-InstallerProgress $Msg $pct
    }

    function Invoke-Step([string]$Msg, [scriptblock]$Work, [object[]]$WorkArgs = @()) {
        $St.Step++
        $before = [int][Math]::Floor(($St.Step - 1) * 100 / $St.Total)
        $after = [int][Math]::Floor($St.Step * 100 / $St.Total)
        Set-InstallerProgress $Msg $before
        $job = Start-Job -ScriptBlock $Work -ArgumentList $WorkArgs
        $failed = $false
        $reason = ''
        try {
            while ($job.State -eq 'Running' -or $job.State -eq 'NotStarted') {
                Start-Sleep -Milliseconds 100
            }
            $null = Receive-Job -Job $job -ErrorAction SilentlyContinue
            if ($job.State -ne 'Completed') {
                $failed = $true
                try { $reason = [string]$job.ChildJobs[0].JobStateInfo.Reason.Message } catch { }
            }
        } finally {
            Remove-Job -Job $job -Force -ErrorAction SilentlyContinue
        }

        if (-not $failed) {
            Set-InstallerProgress $Msg $after
            return
        }

        Write-Progress -Activity 'GigDownloader Installer' -Completed
        Write-Host "Failed: $Msg"
        if ($reason) { Write-Host "Reason: $reason" }
        throw 'GIG_ABORT'
    }

    function Read-Choice {
        try {
            if (-not [Environment]::UserInteractive) { return '1' }
            $reply = Read-Host
            if ([string]::IsNullOrWhiteSpace($reply)) { return '1' }
            return $reply.Trim()
        } catch {
            return '1'
        }
    }

    # Puts uv's tool folder (where gig.exe lives) on the user PATH and on this session's PATH.
    function Add-ToolBinToPath {
        $bin = ''
        try { $bin = ((& uv tool dir --bin) | Out-String).Trim() } catch { }
        if (-not $bin) { $bin = Join-Path $HOME '.local\bin' }

        $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
        if ($null -eq $userPath) { $userPath = '' }
        $present = $false
        foreach ($p in ($userPath -split ';')) {
            if ($p -and ($p.TrimEnd('\') -ieq $bin.TrimEnd('\'))) { $present = $true }
        }
        if (-not $present) {
            if ($userPath) { $newPath = $bin + ';' + $userPath } else { $newPath = $bin }
            [Environment]::SetEnvironmentVariable('Path', $newPath, 'User')
        }

        $sessionHas = $false
        foreach ($p in ($env:Path -split ';')) {
            if ($p -and ($p.TrimEnd('\') -ieq $bin.TrimEnd('\'))) { $sessionHas = $true }
        }
        if (-not $sessionHas) { $env:Path = $bin + ';' + $env:Path }
    }

    # ---------------------------- Step scripts ----------------------------
    $UvWork = {
        $ErrorActionPreference = 'Continue'
        $ProgressPreference = 'SilentlyContinue'
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
        if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
            $env:UV_NO_MODIFY_PATH = '1'
            Invoke-RestMethod -UseBasicParsing -Uri 'https://astral.sh/uv/install.ps1' | Invoke-Expression
            $env:Path = (Join-Path $HOME '.local\bin') + ';' + (Join-Path $HOME '.cargo\bin') + ';' + $env:Path
        }
        if (-not (Get-Command uv -ErrorAction SilentlyContinue)) { throw 'uv was not found after installing it' }
        & uv --version
    }

    $AppWork = {
        param($Zip)
        $ErrorActionPreference = 'Continue'
        & uv tool install --force --reinstall --python 3.12 --with 'yt-dlp[default]' --with imageio-ffmpeg "gigdownloader @ $Zip" 2>&1 | ForEach-Object { "$_" }
        if ($LASTEXITCODE -ne 0) { throw "uv tool install failed (exit code $LASTEXITCODE)" }
    }

    $DenoWork = {
        param($Url, $Dest)
        $ErrorActionPreference = 'Stop'
        $ProgressPreference = 'SilentlyContinue'
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
        $tmp = Join-Path ([IO.Path]::GetTempPath()) ('gig_deno_' + [Guid]::NewGuid().ToString('N'))
        New-Item -ItemType Directory -Path $tmp -Force | Out-Null
        try {
            $zip = Join-Path $tmp 'deno.zip'
            Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $zip
            New-Item -ItemType Directory -Path $Dest -Force | Out-Null
            Expand-Archive -Path $zip -DestinationPath $Dest -Force
            $exe = Join-Path $Dest 'deno.exe'
            if (-not (Test-Path $exe)) { throw 'deno.exe was not found in the download' }
            & $exe --version
        } finally {
            Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
        }
    }

    $UninstallWork = {
        $ErrorActionPreference = 'Continue'
        if (Get-Command uv -ErrorAction SilentlyContinue) {
            & uv tool uninstall gigdownloader 2>&1 | ForEach-Object { "$_" }
        }
    }

    # ------------------------------- Main ---------------------------------
    $oldEnc = $null
    try {
        try { $oldEnc = [Console]::OutputEncoding; [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { }

        Show-Header

        if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
            Show-Box 'This installer is for Windows' @('On Linux, macOS or Termux use install.sh instead.') $Y
            return
        }

        # Already installed? Offer reinstall / uninstall (like the Termux installer)
        if ($Action -eq 'install') {
            $existing = Get-Command gig -ErrorAction SilentlyContinue
            if ($existing) {
                Write-Host (' ' + $GRAY + $DOT + $N + ' GigDownloader is already installed at ' + $W + $existing.Source + $N)
                Write-Host -NoNewline (' Choose an action: ' + $C + '[1]' + $N + ' Reinstall/Update  ' + $C + '[2]' + $N + ' Uninstall  ' + $C + '[3]' + $N + ' Exit: ')
                $choice = Read-Choice
                        switch ($choice) {
                    '2' { $Action = 'uninstall' }
                    '3' { Write-Host ''; return }
                    default { $Action = 'update' }
                }
                Write-Host ''
            }
        }

        $sw = [Diagnostics.Stopwatch]::StartNew()

        if ($Action -eq 'uninstall') {
            $St.Total = 2
            Invoke-Step 'Removing GigDownloader' $UninstallWork
            if (Test-Path $BinDir) { Remove-Item -Recurse -Force $BinDir -ErrorAction SilentlyContinue }
            Show-Done 'Removed Deno'
            Write-Progress -Activity 'GigDownloader Installer' -Completed
            Write-Host ''
            Show-Rule 45 $G
            Write-Host (' ' + $G + $CHK + ' GigDownloader removed' + $N)
            Show-Rule 45 $G
            Write-Host ''
            Write-Host (' ' + $GRAY + 'Your downloads (GigVideos / GigAudios) and ~\.gigdownloader\cookies.txt were left untouched.' + $N)
            Write-Host ''
            return
        }

        # ---- install / update ----
        $St.Total = 4
        Invoke-Step 'Installing uv (Python manager)' $UvWork
        Invoke-Step 'Installing GigDownloader' $AppWork @($AppZip)

        $denoOnPath = Get-Command deno -ErrorAction SilentlyContinue
        $denoLocal  = Test-Path (Join-Path $BinDir 'deno.exe')
        $arch = $env:PROCESSOR_ARCHITECTURE
        if ($env:PROCESSOR_ARCHITEW6432) { $arch = $env:PROCESSOR_ARCHITEW6432 }
        if ($denoOnPath -or $denoLocal) {
            Show-Done 'Deno already installed'
        } elseif ($arch -ne 'AMD64' -and $arch -ne 'ARM64') {
            Show-Skip 'Deno skipped (unsupported system) - YouTube needs Node.js 22+'
            [void]$St.Notes.Add('No Deno build for this system. For full YouTube quality install Node.js 22 or newer.')
        } else {
            $denoUrl = 'https://github.com/denoland/deno/releases/latest/download/deno-x86_64-pc-windows-msvc.zip'
            Invoke-Step 'Installing Deno (YouTube engine)' $DenoWork @($denoUrl, $BinDir)
        }

        Add-ToolBinToPath
        Show-Done 'Command added: gig'
        Write-Progress -Activity 'GigDownloader Installer' -Completed

        $sw.Stop()
        $ruleW = [Math]::Min(45, (Get-Cols))
        Write-Host ''
        Show-Rule $ruleW $G
        Write-Host (' ' + $G + $CHK + ' Installation completed successfully' + $N + '  ' + $GRAY + '(' + [int]$sw.Elapsed.TotalSeconds + 's)' + $N)
        Show-Rule $ruleW $G
        Write-Host ''
        Write-Host (' ' + $Y + $PLAY + ' Start it by typing:' + $N)
        Write-Host ('   ' + $C + 'gig' + $N)
        Write-Host ''
        Write-Host (' ' + $GRAY + 'Also available:' + $N + ' gigdownloader ' + [string][char]0x00B7 + ' gig --check ' + [string][char]0x00B7 + ' gig --help')
        foreach ($note in $St.Notes) {
            Write-Host ''
            Write-Host (' ' + $Y + $ARROW + $N + ' ' + $note)
        }
        Write-Host ''
    } catch {
        if ($_.Exception.Message -ne 'GIG_ABORT') {
            Write-Host ''
            Write-Host ('Error: ' + $_.Exception.Message)
            Write-Host ''
        }
    } finally {
        if ($oldEnc) { try { [Console]::OutputEncoding = $oldEnc } catch { } }
    }
} $(if ($args.Count -gt 0) { [string]$args[0] } else { [string]$env:GIG_ACTION })

