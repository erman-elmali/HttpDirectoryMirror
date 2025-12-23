# =========================
# Ayarlar
# =========================
$BaseUrl   = "http://MySource/webshares/APP_Exports/"   # SONUNDA / OLSUN
$TargetDir = "\\MyDestination\Share\ExportApps\BrokerCopy"

# Hedef klasör yoksa oluştur
New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null

$baseUri = [Uri]$BaseUrl

# Döngüye girmemek için
$visitedDirs = New-Object 'System.Collections.Generic.HashSet[string]'

function Get-LocalPathFromUri {
    param([Uri]$u)

    # Base path altındaki relatif path
    $basePath = $baseUri.AbsolutePath
    $absPath  = $u.AbsolutePath

    if (-not $absPath.StartsWith($basePath)) { return $null }

    $rel = $absPath.Substring($basePath.Length).TrimStart('/')

    # URL decode (space vs %20 vb.)
    $relDecoded = [Uri]::UnescapeDataString($rel)

    return (Join-Path $TargetDir $relDecoded)
}

function Download-WebDirectory {
    param([Uri]$dirUri)

    # Normalleştir: klasör gibi bitmiyorsa / ekle
    if (-not $dirUri.AbsoluteUri.EndsWith("/")) {
        $dirUri = [Uri]($dirUri.AbsoluteUri + "/")
    }

    if ($visitedDirs.Contains($dirUri.AbsoluteUri)) { return }
    $visitedDirs.Add($dirUri.AbsoluteUri) | Out-Null

    Write-Host "Listing: $($dirUri.AbsoluteUri)"

    $resp = Invoke-WebRequest -Uri $dirUri -UseBasicParsing -ErrorAction Stop

    foreach ($lnk in $resp.Links) {
        if (-not $lnk.href) { continue }

        $href = $lnk.href.Trim()

        # Parent / boş / anchor / query / mailto vb. atla
        if ($href -eq "../" -or $href -eq "./" -or $href -eq "." ) { continue }
        if ($href.StartsWith("#") -or $href.StartsWith("?") -or $href.StartsWith("mailto:")) { continue }

        # Linki tam URI'ye çevir
        $itemUri = [Uri]::new($dirUri, $href)

        # Sadece base dizin altında olanları takip et
        if (-not $itemUri.AbsolutePath.StartsWith($baseUri.AbsolutePath)) { continue }

        $isDir = $itemUri.AbsoluteUri.EndsWith("/")

        $localPath = Get-LocalPathFromUri -u $itemUri
        if (-not $localPath) { continue }

        if ($isDir) {
            New-Item -ItemType Directory -Path $localPath -Force | Out-Null
            Download-WebDirectory -dirUri $itemUri
        }
        else {
            $parent = Split-Path $localPath -Parent
            New-Item -ItemType Directory -Path $parent -Force | Out-Null

            Write-Host "Downloading: $($itemUri.AbsoluteUri)"
            Invoke-WebRequest -Uri $itemUri -OutFile $localPath -UseBasicParsing -ErrorAction Stop
        }
    }
}

# Başlat
Download-WebDirectory -dirUri $baseUri

Write-Host "Tüm dosya ve dizinler kopyalandı: $TargetDir"
