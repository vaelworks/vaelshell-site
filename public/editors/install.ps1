<#
.SYNOPSIS
  VaelShell (.vsh/.vshm) editor integrations installer (PowerShell).

.DESCRIPTION
  Installs the in-tree editor files from this repository checkout into
  per-editor config/extension directories (XDG / OS-native paths).
  It NEVER touches shell profiles (.bashrc, .zshrc, .profile, ...) and
  uninstall only removes the VaelShell files/directories it installed.

  Requires Windows PowerShell 5.1 or PowerShell 7+ (pwsh). All flags
  accept both PowerShell style (-DryRun) and GNU style (--dry-run).

.EXAMPLE
  .\editors\install.ps1 -List
  .\editors\install.ps1 --list

.EXAMPLE
  .\editors\install.ps1 -DryRun vscode vim nano
  .\editors\install.ps1 --dry-run vscode vim nano

.EXAMPLE
  .\editors\install.ps1 vscode vim nano fresh neovim

.EXAMPLE
  .\editors\install.ps1 -All

.EXAMPLE
  .\editors\install.ps1 -Uninstall vscode vim nano
  .\editors\install.ps1 --uninstall vscode vim nano

.EXAMPLE
  .\editors\install.ps1 -Force vscode

.EXAMPLE
  # Remote install ( irm | iex cannot take positional arguments, so pass
  # targets through $env:VSH_EDITORS; $env:VSH_REF pins branch/tag, default 'dev' ):
  $env:VSH_EDITORS = 'vscode,visual-studio'
  irm https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.ps1 | iex

.EXAMPLE
  # Or download & run, which accepts flags directly:
  irm https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.ps1 -OutFile install-editors.ps1
  .\install-editors.ps1 vscode visual-studio --dry-run
#>
[CmdletBinding()]
param(
  # Everything after the script name is parsed by hand below so that the
  # same GNU-style flags work on every platform (--list, --dry-run/-n,
  # --uninstall, --force, --all, --help/-h) as well as PowerShell-style
  # switches (-List, -DryRun, -Uninstall, -Force, -All, -Help).
  [Parameter(ValueFromRemainingArguments = $true)]
  [string[]]$Remaining = @()
)

$ErrorActionPreference = 'Stop'

$script:EditorsDir = $PSScriptRoot
if ([string]::IsNullOrEmpty($script:EditorsDir)) {
  $script:EditorsDir = Join-Path (Get-Location).Path 'editors'
}

$script:AllEditors = @(
  'vscode', 'cursor', 'windsurf', 'vscodium', 'visual-studio',
  'neovim', 'vim', 'nano', 'fresh', 'ttt', 'helix', 'sublime',
  'bat', 'emacs', 'zed', 'jetbrains'
)

$script:DryRun = $false
$script:Uninstall = $false
$script:Force = $false
$script:WantAll = $false
$script:WantList = $false
$script:WantHelp = $false
$script:Targets = @()

# Hint state that must survive into Show-Hint for the current editor.
$script:NanoDst = ''
$script:EmacsDst = ''
$script:JetbrainsDst = ''

# Temp clone created by the remote self-bootstrap below (empty on the local
# fast path); removed in its finally block.
$script:TmpClone = ''

function Get-Usage {
  @(
    'Usage: editors\install.ps1 [options] <editor>...',
    '',
    'Install VaelShell editor integrations from this checkout.',
    '',
    'Editors:',
    '  vscode          VS Code extension (~/.vscode/extensions/vaelshell)',
    '  cursor          Cursor extension (~/.cursor/extensions/vaelshell)',
    '  windsurf        Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)',
    '  vscodium        VSCodium extension (~/.vscode-oss/extensions/vaelshell)',
    '  visual-studio   Visual Studio TextMate bundle (Windows; %USERPROFILE%\.vs\Extensions\vaelshell)',
    '  neovim          Neovim ftdetect/syntax/ftplugin ($XDG_CONFIG_HOME/nvim or %LOCALAPPDATA%\nvim)',
    '  vim             Classic Vim files (~/.vim, ~/vimfiles on Windows)',
    '  nano            GNU Nano syntax (~/.nano/vaelshell.nanorc; prints include reminder)',
    '  fresh           Fresh language package ($XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)',
    '  ttt             TTT TextMate grammar ($XDG_CONFIG_HOME/ttt/grammars/...)',
    '  helix           Helix highlight queries ($XDG_CONFIG_HOME/helix/runtime/queries/vaelshell/...)',
    '  sublime         Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)',
    '  bat             bat/delta syntax ($XDG_CONFIG_HOME/bat/syntaxes/vaelshell.sublime-syntax)',
    '  emacs           Emacs treesit mode ($XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)',
    '  zed             Zed extension work dir ($XDG_CONFIG_HOME/zed/extensions/work/vaelshell)',
    '  jetbrains       JetBrains TextMate bundle ($XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)',
    '',
    'Options:',
    '  --list          List all supported editor targets',
    '  --help, -h      Show this help',
    '  --all           Install all applicable editors (visual-studio is Windows-only)',
    '  --dry-run, -n   Log planned operations without modifying disk',
    '  --uninstall     Remove only the installed VaelShell files',
    '  --force         Overwrite existing installed VaelShell files',
    '',
    'PowerShell-style switches (-List, -DryRun, -Uninstall, -Force, -All, -Help) work too.',
    'This installer never edits shell profiles (.bashrc, .zshrc, .profile, ...).',
    '',
    'Remote install (no checkout needed; requires git. $env:VSH_REF pins the branch/tag',
    'to clone, default ''dev''; --list/--help/--uninstall never clone):',
    '  $env:VSH_EDITORS=''vscode,visual-studio''; irm https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.ps1 | iex',
    '  irm https://raw.githubusercontent.com/vaelworks/vaelshell/dev/editors/install.ps1 -OutFile install-editors.ps1; .\install-editors.ps1 vscode visual-studio --dry-run'
  )
}

function Show-Usage {
  Get-Usage | ForEach-Object { Write-Output $_ }
}

function Show-List {
  Write-Output 'Supported editor targets:'
  Write-Output '  vscode         VS Code extension (~/.vscode/extensions/vaelshell)'
  Write-Output '  cursor         Cursor extension (~/.cursor/extensions/vaelshell)'
  Write-Output '  windsurf       Windsurf extension (~/.codeium/windsurf/extensions/vaelshell)'
  Write-Output '  vscodium       VSCodium extension (~/.vscode-oss/extensions/vaelshell)'
  Write-Output '  visual-studio  Visual Studio TextMate bundle (Windows only for --all)'
  Write-Output '  neovim         Neovim ftdetect/syntax/ftplugin ($XDG_CONFIG_HOME/nvim)'
  Write-Output '  vim            Classic Vim files (~/.vim, ~/vimfiles on Windows)'
  Write-Output '  nano           GNU Nano syntax (~/.nano/vaelshell.nanorc)'
  Write-Output '  fresh          Fresh language package ($XDG_CONFIG_HOME/fresh/packages/vaelshell-fresh)'
  Write-Output '  ttt            TTT TextMate grammar ($XDG_CONFIG_HOME/ttt/grammars/...)'
  Write-Output '  helix          Helix highlight queries + languages.toml merge hint'
  Write-Output '  sublime        Sublime Text syntax (Packages/User/vaelshell.sublime-syntax)'
  Write-Output '  bat            bat/delta syntax ($XDG_CONFIG_HOME/bat/syntaxes/...)'
  Write-Output '  emacs          Emacs treesit mode ($XDG_CONFIG_HOME/emacs/lisp/vaelshell-ts-mode.el)'
  Write-Output '  zed            Zed extension work dir ($XDG_CONFIG_HOME/zed/extensions/work/vaelshell)'
  Write-Output '  jetbrains      JetBrains TextMate bundle ($XDG_DATA_HOME/vaelshell/jetbrains-textmate-bundle)'
}

function Stop-WithError {
  param([string]$Message, [int]$Code = 1)
  [Console]::Error.WriteLine("error: $Message")
  exit $Code
}

function Test-IsWindows {
  # $IsWindows does not exist on Windows PowerShell 5.1.
  $isWindowsVar = Get-Variable -Name IsWindows -ErrorAction SilentlyContinue
  if ($null -ne $isWindowsVar) { return [bool]$IsWindows }
  return (([Environment]::OSVersion.Platform -eq 'Win32NT') -or ($env:OS -eq 'Windows_NT'))
}

function Test-IsDarwin {
  $isMacVar = Get-Variable -Name IsMacOS -ErrorAction SilentlyContinue
  if ($null -ne $isMacVar) { return [bool]$IsMacOS }
  return ($env:OS -eq 'Darwin')
}

function Get-EnvValue {
  param([string]$Name)
  $v = [Environment]::GetEnvironmentVariable($Name)
  if ([string]::IsNullOrEmpty($v)) { return $null }
  return $v
}

function Get-HomeDir {
  $h = Get-EnvValue 'HOME'
  if ($null -ne $h) { return $h }
  $up = Get-EnvValue 'USERPROFILE'
  if ($null -ne $up) { return $up }
  return $HOME
}

function Get-ConfigHome {
  param([string]$HomeDir)
  $x = Get-EnvValue 'XDG_CONFIG_HOME'
  if ($null -ne $x) { return $x }
  if (Test-IsWindows) {
    $la = Get-EnvValue 'LOCALAPPDATA'
    if ($null -ne $la) { return $la }
    $ad = Get-EnvValue 'APPDATA'
    if ($null -ne $ad) { return $ad }
  }
  return (Join-Path $HomeDir '.config')
}

function Get-DataHome {
  param([string]$HomeDir)
  $x = Get-EnvValue 'XDG_DATA_HOME'
  if ($null -ne $x) { return $x }
  if (Test-IsWindows) {
    $la = Get-EnvValue 'LOCALAPPDATA'
    if ($null -ne $la) { return $la }
  }
  return (Join-Path (Join-Path $HomeDir '.local') 'share')
}

function Get-SublimeUserDir {
  param([string]$HomeDir, [string]$ConfigHome)
  if (Test-IsWindows) {
    $ad = Get-EnvValue 'APPDATA'
    if ($null -ne $ad) {
      return (Join-Path (Join-Path (Join-Path $ad 'Sublime Text') 'Packages') 'User')
    }
  }
  if (Test-IsDarwin) {
    return (Join-Path (Join-Path (Join-Path (Join-Path $HomeDir 'Library') 'Application Support') 'Sublime Text') 'Packages/User')
  }
  return (Join-Path (Join-Path (Join-Path $ConfigHome 'sublime-text') 'Packages') 'User')
}

function Join-Many {
  param([string[]]$Parts)
  $result = $Parts[0]
  for ($i = 1; $i -lt $Parts.Count; $i++) {
    $result = Join-Path $result $Parts[$i]
  }
  return $result
}

function Add-Target {
  param([string]$Editor)
  if ($script:Targets -notcontains $Editor) {
    $script:Targets += $Editor
  }
}

function Get-AllTargets {
  $result = @()
  foreach ($t in $script:AllEditors) {
    if ($t -eq 'visual-studio' -and -not (Test-IsWindows)) { continue }
    $result += $t
  }
  return $result
}

function Test-LocalSources {
  # Sentinel for "the sibling editors/ tree this script lives in is here".
  $sentinel = Join-Path $script:EditorsDir 'vim/syntax/vaelshell.vim'
  return (Test-Path -LiteralPath $sentinel -PathType Leaf)
}

function Assert-SourceDir {
  param([string]$Path)
  $ok = $false
  if (Test-Path -LiteralPath $Path -PathType Container) {
    $first = Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $first) { $ok = $true }
  }
  if (-not $ok) {
    Stop-WithError "required source directory '$Path' is missing or empty - run 'git submodule update --init --recursive' (or clone with --recursive) and retry" 1
  }
}

function Assert-SourceFile {
  param([string]$Path)
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
    Stop-WithError "required source file '$Path' is missing - if this checkout is missing submodules, run 'git submodule update --init --recursive' and retry" 1
  }
}

function Test-Editor {
  param([string]$Editor)
  $base = $script:EditorsDir
  switch ($Editor) {
    { $_ -in @('vscode', 'cursor', 'windsurf', 'vscodium', 'visual-studio', 'jetbrains') } {
      Assert-SourceDir (Join-Path $base 'vscode')
      Assert-SourceFile (Join-Many @($base, 'vscode', 'syntaxes', 'vaelshell.tmLanguage.json'))
    }
    'neovim' {
      Assert-SourceDir (Join-Path $base 'neovim')
      Assert-SourceFile (Join-Many @($base, 'neovim', 'ftdetect', 'vaelshell.lua'))
      Assert-SourceFile (Join-Many @($base, 'neovim', 'syntax', 'vaelshell.vim'))
      Assert-SourceFile (Join-Many @($base, 'neovim', 'ftplugin', 'vaelshell.lua'))
    }
    'vim' {
      Assert-SourceDir (Join-Path $base 'vim')
      Assert-SourceFile (Join-Many @($base, 'vim', 'ftdetect', 'vaelshell.vim'))
      Assert-SourceFile (Join-Many @($base, 'vim', 'syntax', 'vaelshell.vim'))
      Assert-SourceFile (Join-Many @($base, 'vim', 'ftplugin', 'vaelshell.vim'))
    }
    'nano' { Assert-SourceFile (Join-Many @($base, 'nano', 'vaelshell.nanorc')) }
    'fresh' { Assert-SourceDir (Join-Path $base 'fresh') }
    'ttt' { Assert-SourceFile (Join-Many @($base, 'ttt', 'vaelshell.tmLanguage.json')) }
    'helix' {
      Assert-SourceDir (Join-Path $base 'tree-sitter')
      Assert-SourceFile (Join-Many @($base, 'tree-sitter', 'queries', 'highlights.scm'))
      Assert-SourceFile (Join-Many @($base, 'helix', 'languages.toml'))
    }
    'sublime' { Assert-SourceFile (Join-Many @($base, 'sublime', 'vaelshell.sublime-syntax')) }
    'bat' { Assert-SourceFile (Join-Many @($base, 'sublime', 'vaelshell.sublime-syntax')) }
    'emacs' { Assert-SourceFile (Join-Many @($base, 'emacs', 'vaelshell-ts-mode.el')) }
    'zed' { Assert-SourceDir (Join-Path $base 'zed') }
    default { Stop-WithError "unknown editor: $Editor" 2 }
  }
}

function Copy-Tree {
  param([string]$Src, [string]$Dst)
  $null = New-Item -ItemType Directory -Force -Path $Dst
  $items = Get-ChildItem -LiteralPath $Src -Force | Where-Object { $_.Name -ne '.git' }
  foreach ($item in $items) {
    $target = Join-Path $Dst $item.Name
    if ($item.PSIsContainer) {
      Copy-Tree -Src $item.FullName -Dst $target
    } else {
      Copy-Item -LiteralPath $item.FullName -Destination $target -Force
    }
  }
}

function Install-File {
  param([string]$Src, [string]$Dst)
  if ($script:DryRun) {
    if ((Test-Path -LiteralPath $Dst) -and -not $script:Force) {
      Write-Output "[dry-run] skip $Dst (exists; use --force to overwrite)"
    } else {
      Write-Output "[dry-run] install-file $Src -> $Dst"
    }
    return
  }
  if ((Test-Path -LiteralPath $Dst) -and -not $script:Force) {
    Write-Output "skip $Dst (exists; use --force to overwrite)"
    return
  }
  $parent = Split-Path -Parent $Dst
  $null = New-Item -ItemType Directory -Force -Path $parent
  Copy-Item -LiteralPath $Src -Destination $Dst -Force
  Write-Output "installed $Dst"
}

function Install-Dir {
  param([string]$Src, [string]$Dst)
  if ($script:DryRun) {
    if ((Test-Path -LiteralPath $Dst) -and -not $script:Force) {
      Write-Output "[dry-run] skip $Dst (exists; use --force to overwrite)"
    } else {
      Write-Output "[dry-run] install-dir $Src -> $Dst"
    }
    return
  }
  if ((Test-Path -LiteralPath $Dst) -and -not $script:Force) {
    Write-Output "skip $Dst (exists; use --force to overwrite)"
    return
  }
  if ((Test-Path -LiteralPath $Dst) -and $script:Force) {
    Remove-Item -LiteralPath $Dst -Recurse -Force
  }
  Copy-Tree -Src $Src -Dst $Dst
  Write-Output "installed $Dst"
}

function Uninstall-Path {
  param([string]$Path)
  if ($script:DryRun) {
    Write-Output "[dry-run] remove $Path"
    return
  }
  if (Test-Path -LiteralPath $Path) {
    Remove-Item -LiteralPath $Path -Recurse -Force
    Write-Output "removed $Path"
  } else {
    Write-Output "not installed (nothing to remove): $Path"
  }
}

function Uninstall-File {
  param([string]$Path)
  if ($script:DryRun) {
    Write-Output "[dry-run] remove $Path"
    return
  }
  if (Test-Path -LiteralPath $Path -PathType Leaf) {
    Remove-Item -LiteralPath $Path -Force
    Write-Output "removed $Path"
  } else {
    Write-Output "not installed (nothing to remove): $Path"
  }
}

function Show-Hint {
  param([string]$Editor, [string]$ConfigHome)
  $base = $script:EditorsDir
  switch ($Editor) {
    'nano' {
      Write-Output 'nano: add this line to ~/.nanorc yourself (the installer does not edit it):'
      Write-Output "  include `"$($script:NanoDst)`""
    }
    'helix' {
      Write-Output 'helix: merge the language config (not done automatically):'
      Write-Output "  cat `"$(Join-Path $base 'helix/languages.toml')`" >> `"$(Join-Path $ConfigHome 'helix/languages.toml')`""
      Write-Output '  hx --grammar fetch && hx --grammar build'
    }
    'bat' {
      Write-Output 'bat: rebuild the syntax cache:'
      Write-Output '  bat cache --build'
    }
    'jetbrains' {
      Write-Output 'jetbrains: in Settings/Preferences -> Editor -> TextMate Bundles, click + and add this exact path:'
      Write-Output "  $($script:JetbrainsDst)"
    }
    'zed' {
      Write-Output "zed: if the copied work directory is not picked up, use the command palette 'zed: install dev extension' (Extensions panel -> Install Dev Extension) and select:"
      Write-Output "  $(Join-Path $base 'zed')"
    }
    'emacs' {
      Write-Output 'emacs: add to your init file:'
      Write-Output "  (add-to-list 'load-path `"$(Split-Path -Parent $script:EmacsDst)`")"
      Write-Output "  (require 'vaelshell-ts-mode)"
    }
    { $_ -in @('vscode', 'cursor', 'windsurf', 'vscodium') } {
      Write-Output "$Editor`: restart the editor (or reload the window) to pick up the extension."
    }
    'visual-studio' { Write-Output 'visual-studio: restart Visual Studio to pick up the TextMate bundle.' }
    'sublime' { Write-Output 'sublime: restart Sublime Text (or reopen the file) to pick up the syntax.' }
    'fresh' { Write-Output 'fresh: restart Fresh to pick up the vaelshell-fresh language package.' }
    'neovim' { Write-Output 'neovim: restart neovim (or reopen the file) to pick up filetype/syntax detection.' }
    'vim' { Write-Output 'vim: restart vim (or reopen the file) to pick up filetype/syntax detection.' }
    'ttt' { Write-Output 'ttt: restart TTT and reopen a .vsh/.vshm file to verify highlighting.' }
    default { }
  }
}

function Install-Editor {
  param([string]$Editor, [string]$HomeDir, [string]$ConfigHome, [string]$DataHome)
  $base = $script:EditorsDir
  switch ($Editor) {
    'vscode' { Install-Dir -Src (Join-Path $base 'vscode') -Dst (Join-Many @($HomeDir, '.vscode', 'extensions', 'vaelshell')) }
    'cursor' { Install-Dir -Src (Join-Path $base 'vscode') -Dst (Join-Many @($HomeDir, '.cursor', 'extensions', 'vaelshell')) }
    'windsurf' { Install-Dir -Src (Join-Path $base 'vscode') -Dst (Join-Many @($HomeDir, '.codeium', 'windsurf', 'extensions', 'vaelshell')) }
    'vscodium' { Install-Dir -Src (Join-Path $base 'vscode') -Dst (Join-Many @($HomeDir, '.vscode-oss', 'extensions', 'vaelshell')) }
    'visual-studio' { Install-Dir -Src (Join-Path $base 'vscode') -Dst (Join-Many @($HomeDir, '.vs', 'Extensions', 'vaelshell')) }
    'neovim' {
      $dst = Join-Path $ConfigHome 'nvim'
      Install-File -Src (Join-Many @($base, 'neovim', 'ftdetect', 'vaelshell.lua')) -Dst (Join-Many @($dst, 'ftdetect', 'vaelshell.lua'))
      Install-File -Src (Join-Many @($base, 'neovim', 'syntax', 'vaelshell.vim')) -Dst (Join-Many @($dst, 'syntax', 'vaelshell.vim'))
      Install-File -Src (Join-Many @($base, 'neovim', 'ftplugin', 'vaelshell.lua')) -Dst (Join-Many @($dst, 'ftplugin', 'vaelshell.lua'))
    }
    'vim' {
      if (Test-IsWindows) { $dst = Join-Path $HomeDir 'vimfiles' } else { $dst = Join-Path $HomeDir '.vim' }
      Install-File -Src (Join-Many @($base, 'vim', 'ftdetect', 'vaelshell.vim')) -Dst (Join-Many @($dst, 'ftdetect', 'vaelshell.vim'))
      Install-File -Src (Join-Many @($base, 'vim', 'syntax', 'vaelshell.vim')) -Dst (Join-Many @($dst, 'syntax', 'vaelshell.vim'))
      Install-File -Src (Join-Many @($base, 'vim', 'ftplugin', 'vaelshell.vim')) -Dst (Join-Many @($dst, 'ftplugin', 'vaelshell.vim'))
    }
    'nano' {
      $script:NanoDst = Join-Many @($HomeDir, '.nano', 'vaelshell.nanorc')
      Install-File -Src (Join-Many @($base, 'nano', 'vaelshell.nanorc')) -Dst $script:NanoDst
    }
    'fresh' { Install-Dir -Src (Join-Path $base 'fresh') -Dst (Join-Many @($ConfigHome, 'fresh', 'packages', 'vaelshell-fresh')) }
    'ttt' { Install-File -Src (Join-Many @($base, 'ttt', 'vaelshell.tmLanguage.json')) -Dst (Join-Many @($ConfigHome, 'ttt', 'grammars', 'vaelshell.tmLanguage.json')) }
    'helix' { Install-File -Src (Join-Many @($base, 'tree-sitter', 'queries', 'highlights.scm')) -Dst (Join-Many @($ConfigHome, 'helix', 'runtime', 'queries', 'vaelshell', 'highlights.scm')) }
    'sublime' { Install-File -Src (Join-Many @($base, 'sublime', 'vaelshell.sublime-syntax')) -Dst (Join-Path (Get-SublimeUserDir $HomeDir $ConfigHome) 'vaelshell.sublime-syntax') }
    'bat' { Install-File -Src (Join-Many @($base, 'sublime', 'vaelshell.sublime-syntax')) -Dst (Join-Many @($ConfigHome, 'bat', 'syntaxes', 'vaelshell.sublime-syntax')) }
    'emacs' {
      $script:EmacsDst = Join-Many @($ConfigHome, 'emacs', 'lisp', 'vaelshell-ts-mode.el')
      Install-File -Src (Join-Many @($base, 'emacs', 'vaelshell-ts-mode.el')) -Dst $script:EmacsDst
    }
    'zed' { Install-Dir -Src (Join-Path $base 'zed') -Dst (Join-Many @($ConfigHome, 'zed', 'extensions', 'work', 'vaelshell')) }
    'jetbrains' {
      $script:JetbrainsDst = Join-Many @($DataHome, 'vaelshell', 'jetbrains-textmate-bundle')
      Install-Dir -Src (Join-Path $base 'vscode') -Dst $script:JetbrainsDst
    }
    default { Stop-WithError "unknown editor: $Editor" 2 }
  }
  Show-Hint -Editor $Editor -ConfigHome $ConfigHome
}

function Uninstall-Editor {
  param([string]$Editor, [string]$HomeDir, [string]$ConfigHome, [string]$DataHome)
  switch ($Editor) {
    'vscode' { Uninstall-Path -Path (Join-Many @($HomeDir, '.vscode', 'extensions', 'vaelshell')) }
    'cursor' { Uninstall-Path -Path (Join-Many @($HomeDir, '.cursor', 'extensions', 'vaelshell')) }
    'windsurf' { Uninstall-Path -Path (Join-Many @($HomeDir, '.codeium', 'windsurf', 'extensions', 'vaelshell')) }
    'vscodium' { Uninstall-Path -Path (Join-Many @($HomeDir, '.vscode-oss', 'extensions', 'vaelshell')) }
    'visual-studio' { Uninstall-Path -Path (Join-Many @($HomeDir, '.vs', 'Extensions', 'vaelshell')) }
    'neovim' {
      $dst = Join-Path $ConfigHome 'nvim'
      Uninstall-File -Path (Join-Many @($dst, 'ftdetect', 'vaelshell.lua'))
      Uninstall-File -Path (Join-Many @($dst, 'syntax', 'vaelshell.vim'))
      Uninstall-File -Path (Join-Many @($dst, 'ftplugin', 'vaelshell.lua'))
    }
    'vim' {
      if (Test-IsWindows) { $dst = Join-Path $HomeDir 'vimfiles' } else { $dst = Join-Path $HomeDir '.vim' }
      Uninstall-File -Path (Join-Many @($dst, 'ftdetect', 'vaelshell.vim'))
      Uninstall-File -Path (Join-Many @($dst, 'syntax', 'vaelshell.vim'))
      Uninstall-File -Path (Join-Many @($dst, 'ftplugin', 'vaelshell.vim'))
    }
    'nano' { Uninstall-File -Path (Join-Many @($HomeDir, '.nano', 'vaelshell.nanorc')) }
    'fresh' { Uninstall-Path -Path (Join-Many @($ConfigHome, 'fresh', 'packages', 'vaelshell-fresh')) }
    'ttt' { Uninstall-File -Path (Join-Many @($ConfigHome, 'ttt', 'grammars', 'vaelshell.tmLanguage.json')) }
    'helix' { Uninstall-File -Path (Join-Many @($ConfigHome, 'helix', 'runtime', 'queries', 'vaelshell', 'highlights.scm')) }
    'sublime' { Uninstall-File -Path (Join-Path (Get-SublimeUserDir $HomeDir $ConfigHome) 'vaelshell.sublime-syntax') }
    'bat' { Uninstall-File -Path (Join-Many @($ConfigHome, 'bat', 'syntaxes', 'vaelshell.sublime-syntax')) }
    'emacs' { Uninstall-File -Path (Join-Many @($ConfigHome, 'emacs', 'lisp', 'vaelshell-ts-mode.el')) }
    'zed' { Uninstall-Path -Path (Join-Many @($ConfigHome, 'zed', 'extensions', 'work', 'vaelshell')) }
    'jetbrains' { Uninstall-Path -Path (Join-Many @($DataHome, 'vaelshell', 'jetbrains-textmate-bundle')) }
    default { Stop-WithError "unknown editor: $Editor" 2 }
  }
}

# --- argument parsing -------------------------------------------------------
# `irm ... | iex` cannot take positional arguments, so targets (and even
# flags) may also be supplied through $env:VSH_EDITORS, e.g.
#   $env:VSH_EDITORS = 'vscode,visual-studio'; irm <url> | iex
$parseArgs = @()
if ($null -ne $Remaining) { $parseArgs += @($Remaining) }
$envEditors = Get-EnvValue 'VSH_EDITORS'
if (-not [string]::IsNullOrEmpty($envEditors)) {
  $parseArgs += @($envEditors -split '[,\s]+' | Where-Object { -not [string]::IsNullOrEmpty($_) })
}

foreach ($arg in $parseArgs) {
  $lower = $arg.ToLowerInvariant()
  switch ($lower) {
    { $_ -in @('--list', '-list') } { $script:WantList = $true }
    { $_ -in @('--help', '-help', '-h') } { $script:WantHelp = $true }
    { $_ -in @('--all', '-all') } { $script:WantAll = $true }
    { $_ -in @('--dry-run', '-dry-run', '-dryrun', '-n') } { $script:DryRun = $true }
    { $_ -in @('--uninstall', '-uninstall') } { $script:Uninstall = $true }
    { $_ -in @('--force', '-force') } { $script:Force = $true }
    default {
      if ($arg.StartsWith('-')) {
        [Console]::Error.WriteLine("error: unknown option: $arg")
        Show-Usage
        exit 2
      }
      if ($script:AllEditors -contains $lower) {
        Add-Target $lower
      } else {
        [Console]::Error.WriteLine("error: unknown editor: $arg")
        [Console]::Error.WriteLine("supported editors: $($script:AllEditors -join ' ')")
        exit 2
      }
    }
  }
}

if ($script:WantHelp) {
  Show-Usage
  exit 0
}

if ($script:WantList) {
  Show-List
  exit 0
}

if ($script:WantAll) {
  foreach ($t in (Get-AllTargets)) { Add-Target $t }
}

if ($script:Targets.Count -eq 0) {
  [Console]::Error.WriteLine('error: no editor specified (use --list, --all, or name one or more editors)')
  Show-Usage
  exit 2
}

$homeDir = Get-HomeDir
if ([string]::IsNullOrEmpty($homeDir)) {
  Stop-WithError 'cannot determine home directory (HOME/USERPROFILE unset)' 1
}
$configHome = Get-ConfigHome $homeDir
$dataHome = Get-DataHome $homeDir

# Remote self-bootstrap: when invoked as `irm <url> | iex` ($PSScriptRoot is
# empty) or from a downloaded copy with no sibling editors/ tree, shallow-
# clone this repo into a temp dir and install from the clone. --list/--help
# returned above and --uninstall needs no sources, so neither clones.
# The temp clone is removed in the finally block.
try {
  if (-not $script:Uninstall) {
    $needRemote = $false
    if ([string]::IsNullOrEmpty($PSScriptRoot)) { $needRemote = $true }
    if (-not (Test-LocalSources)) { $needRemote = $true }
    if ($needRemote) {
      $ref = Get-EnvValue 'VSH_REF'
      if ([string]::IsNullOrEmpty($ref)) { $ref = 'dev' }
      if ($null -eq (Get-Command git -ErrorAction SilentlyContinue)) {
        Stop-WithError 'git is required to fetch VaelShell editor sources remotely, but was not found on PATH' 1
      }
      $script:TmpClone = Join-Path ([System.IO.Path]::GetTempPath()) ('vaelshell-editors-' + [guid]::NewGuid().ToString('N'))
      [Console]::Error.WriteLine("vaelshell editors installer: fetching sources (git clone --depth 1 --branch $ref https://github.com/vaelworks/vaelshell.git)")
      $prevErrorActionPreference = $ErrorActionPreference
      $ErrorActionPreference = 'Continue'
      git clone --depth 1 --branch $ref --recurse-submodules --shallow-submodules https://github.com/vaelworks/vaelshell.git $script:TmpClone
      $cloneExit = $LASTEXITCODE
      $ErrorActionPreference = $prevErrorActionPreference
      if ($cloneExit -ne 0) {
        Stop-WithError "failed to fetch VaelShell sources (git clone of branch/tag '$ref' failed) - check network access, that git is installed, and that VSH_REF names a valid branch or tag" 1
      }
      $script:EditorsDir = Join-Path $script:TmpClone 'editors'
      if (-not (Test-LocalSources)) {
        Stop-WithError 'remote clone did not contain editors/vim/syntax/vaelshell.vim - cannot install from it' 1
      }
    }
  }

  # Validate every source up front so a missing submodule fails cleanly
  # before anything is installed. Uninstall needs no sources.
  if (-not $script:Uninstall) {
    foreach ($editor in $script:Targets) { Test-Editor $editor }
  }

  foreach ($editor in $script:Targets) {
    if ($script:Uninstall) {
      Uninstall-Editor -Editor $editor -HomeDir $homeDir -ConfigHome $configHome -DataHome $dataHome
    } else {
      Install-Editor -Editor $editor -HomeDir $homeDir -ConfigHome $configHome -DataHome $dataHome
    }
  }
} finally {
  if (-not [string]::IsNullOrEmpty($script:TmpClone) -and (Test-Path -LiteralPath $script:TmpClone)) {
    Remove-Item -LiteralPath $script:TmpClone -Recurse -Force -ErrorAction SilentlyContinue
  }
}

exit 0
