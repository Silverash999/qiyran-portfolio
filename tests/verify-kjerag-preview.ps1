$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$previewPath = Join-Path $repoRoot 'site\projects\kjerag-travel\index.html'
$pagePaths = @(
  'site\product\index.html',
  'site\game\index.html',
  'site\acgn\index.html'
)
$errors = [System.Collections.Generic.List[string]]::new()

function Add-CheckError([string] $message) {
  $script:errors.Add($message)
}

if (-not (Test-Path -LiteralPath $previewPath)) {
  Add-CheckError "Missing preview entry page: $previewPath"
} else {
  $preview = Get-Content -LiteralPath $previewPath -Raw
  $size = (Get-Item -LiteralPath $previewPath).Length

  if ($size -gt 1MB) {
    Add-CheckError "Preview entry page exceeds 1 MiB: $size bytes"
  }

  foreach ($forbidden in @('/api/', '.env', 'localhost', 'http://', 'https://')) {
    if ($preview -match [regex]::Escape($forbidden)) {
      Add-CheckError "Preview entry page contains forbidden reference: $forbidden"
    }
  }

  foreach ($requiredRoute in @('href="/map"', 'href="/places/')) {
    if ($preview -notmatch [regex]::Escape($requiredRoute)) {
      Add-CheckError "Preview entry page is missing local browse route: $requiredRoute"
    }
  }
  if ($preview -notmatch [regex]::Escape("href.startsWith('/map')")) {
    Add-CheckError 'Preview entry page is missing its local map route handler'
  }
  foreach ($requiredSnippet in @('function setReadOnlyControls()', 'button.disabled = true', 'offline-data.js')) {
    if (-not $preview.Contains($requiredSnippet)) {
      Add-CheckError "Preview entry page is missing read-only preview behavior: $requiredSnippet"
    }
  }

  $assetMatches = [regex]::Matches($preview, '(?:src|href)=["'']([^"''#?]+\.(?:css|js|png|jpe?g|gif|webp|svg|woff2?|ttf|otf))["'']', 'IgnoreCase')
  foreach ($match in $assetMatches) {
    $relativeReference = $match.Groups[1].Value
    $assetPath = [System.IO.Path]::GetFullPath((Join-Path (Split-Path $previewPath) $relativeReference))
    if (-not (Test-Path -LiteralPath $assetPath)) {
      Add-CheckError "Missing preview asset: $relativeReference"
    }
  }
}

$assetRoot = Join-Path $repoRoot 'site\assets\kjerag-travel'
if (Test-Path -LiteralPath $assetRoot) {
  Get-ChildItem -LiteralPath $assetRoot -File -Recurse | ForEach-Object {
    if ($_.Length -ge 100MB) {
      Add-CheckError "Asset exceeds GitHub's 100 MiB file limit: $($_.FullName)"
    }
  }
}
if (-not (Test-Path -LiteralPath (Join-Path $assetRoot 'fonts\LICENSE-Cinzel.txt'))) {
  Add-CheckError 'Missing Cinzel license next to distributed font'
}

foreach ($relativePagePath in $pagePaths) {
  $fullPagePath = Join-Path $repoRoot $relativePagePath
  if (-not (Test-Path -LiteralPath $fullPagePath)) {
    Add-CheckError "Missing portfolio page: $relativePagePath"
    continue
  }

  $page = Get-Content -LiteralPath $fullPagePath -Raw
  $slot = [regex]::Match($page, '<article\b[^>]*data-project-slot="kjerag-travel"[^>]*>.*?</article>', 'IgnoreCase,Singleline')
  if (-not $slot.Success) {
    Add-CheckError "Missing kjerag-travel card: $relativePagePath"
    continue
  }

  $card = $slot.Value
  if ($card -notmatch 'vibe-card__cta') {
    Add-CheckError "Card is missing the preview call-to-action class: $relativePagePath"
  }
  if ($card -match 'COMING SOON') {
    Add-CheckError "Card still has COMING SOON status: $relativePagePath"
  }
  if ($card -notmatch 'href="\.\./projects/kjerag-travel/"') {
    Add-CheckError "Card does not link to ../projects/kjerag-travel/: $relativePagePath"
  }
  foreach ($requiredCardSnippet in @('vibe-card__copy', 'vibe-card__project-type', 'vibe-card__detail', 'vibe-card__preview', 'FULL-STACK PROJECT', 'kjerag-travel-preview.png', 'vibe-card__video')) {
    if ($card -notmatch [regex]::Escape($requiredCardSnippet)) {
      Add-CheckError "Card is missing the detailed preview structure: $requiredCardSnippet in $relativePagePath"
    }
  }
}

if ($errors.Count -gt 0) {
  $errors | ForEach-Object { [Console]::Error.WriteLine($_) }
  exit 1
}

Write-Output 'KJERAG_PREVIEW_CHECK: PASS'
