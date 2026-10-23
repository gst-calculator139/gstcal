<#
    GST Calculator India - Authenticated Local Admin Server & REST API
    Runs on native Windows PowerShell without external dependencies.
    Provides secure session-based authentication to edit, update, delete, and create pages.
#>

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$port = 8080
$workspace = $PSScriptRoot
if (-not $workspace) { $workspace = Get-Location }

$configFile = Join-Path $workspace "admin-config.json"
$backupDir = Join-Path $workspace "backups"
if (-not (Test-Path $backupDir)) {
    New-Item -ItemType Directory -Path $backupDir | Out-Null
}

$trashDir = Join-Path $backupDir "trash"
if (-not (Test-Path $trashDir)) {
    New-Item -ItemType Directory -Path $trashDir | Out-Null
}

$uploadsDir = Join-Path $workspace "uploads"
if (-not (Test-Path $uploadsDir)) {
    New-Item -ItemType Directory -Path $uploadsDir | Out-Null
}

# In-memory Session Cache
$global:ActiveSessions = @{}

# Helper: Compute SHA-256
function Get-Sha256Hash($text) {
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    $hashBytes = $sha256.ComputeHash($bytes)
    return ([System.BitConverter]::ToString($hashBytes)).Replace('-', '').ToLower()
}

# Helper: Load Admin Config
function Get-AdminConfig() {
    if (Test-Path $configFile) {
        $json = [System.IO.File]::ReadAllText($configFile, [System.Text.Encoding]::UTF8)
        return $json | ConvertFrom-Json
    }
    # Fallback default
    return @{
        username = "admin"
        passwordHash = "5e39bcd885d539ecc42dd8269e52aa15cdda36de974efde50ebfec70903cd525"
        sessionTimeoutHours = 12
    }
}

# Helper: Save Admin Config
function Save-AdminConfig($configObj) {
    $json = $configObj | ConvertTo-Json -Depth 5
    [System.IO.File]::WriteAllText($configFile, $json, [System.Text.Encoding]::UTF8)
}

# Helper: Validate Session Token
function Test-AuthToken($request) {
    $authHeader = $request.Headers["Authorization"]
    $token = ""
    if ($authHeader -and $authHeader.StartsWith("Bearer ")) {
        $token = $authHeader.Substring(7).Trim()
    } else {
        $token = $request.Headers["X-Admin-Token"]
    }

    if (-not $token) { return $false }

    if ($global:ActiveSessions.ContainsKey($token)) {
        $expires = $global:ActiveSessions[$token]
        if ((Get-Date) -lt $expires) {
            # Extend session
            $global:ActiveSessions[$token] = (Get-Date).AddHours(12)
            return $true
        } else {
            $global:ActiveSessions.Remove($token)
        }
    }
    return $false
}

$listener = New-Object System.Net.HttpListener
$prefix = "http://localhost:$port/"
$listener.Prefixes.Add($prefix)

try {
    $listener.Start()
    Write-Host "==========================================================" -ForegroundColor Cyan
    Write-Host "  GST Calculator Secure Admin Server is Running" -ForegroundColor Green
    Write-Host "  URL: http://localhost:$port/admin.html" -ForegroundColor Yellow
    Write-Host "  Default Username: admin" -ForegroundColor White
    Write-Host "  Default Password: admin@gst2026" -ForegroundColor White
    Write-Host "  Press Ctrl+C to stop the server" -ForegroundColor Gray
    Write-Host "==========================================================" -ForegroundColor Cyan
} catch {
    Write-Host "ERROR: Could not start HTTP Listener: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

# Helper: Get MIME Type
function Get-MimeType($extension) {
    switch ($extension.ToLower()) {
        ".html" { return "text/html; charset=utf-8" }
        ".css"  { return "text/css; charset=utf-8" }
        ".js"   { return "application/javascript; charset=utf-8" }
        ".json" { return "application/json; charset=utf-8" }
        ".png"  { return "image/png" }
        ".jpg"  { return "image/jpeg" }
        ".jpeg" { return "image/jpeg" }
        ".webp" { return "image/webp" }
        ".gif"  { return "image/gif" }
        ".svg"  { return "image/svg+xml" }
        ".ico"  { return "image/x-icon" }
        ".webmanifest" { return "application/manifest+json" }
        ".bmp"  { return "image/bmp" }
        ".pdf"  { return "application/pdf" }
        ".mp3"  { return "audio/mpeg" }
        ".wav"  { return "audio/wav" }
        ".ogg"  { return "audio/ogg" }
        ".m4a"  { return "audio/mp4" }
        ".aac"  { return "audio/aac" }
        ".mp4"  { return "video/mp4" }
        ".webm" { return "video/webm" }
        ".ogv"  { return "video/ogg" }
        ".mov"  { return "video/quicktime" }
        ".xml"  { return "application/xml; charset=utf-8" }
        ".txt"  { return "text/plain; charset=utf-8" }
        ".csv"  { return "text/csv; charset=utf-8" }
        ".zip"  { return "application/zip" }
        default { return "application/octet-stream" }
    }
}

# Helper: Send JSON Response
function Send-JsonResponse($response, $data, $statusCode = 200) {
    $json = $data | ConvertTo-Json -Depth 10 -Compress
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $response.StatusCode = $statusCode
    $response.ContentType = "application/json; charset=utf-8"
    $response.Headers.Add("Access-Control-Allow-Origin", "*")
    $response.Headers.Add("Access-Control-Allow-Headers", "Content-Type, Authorization, X-Admin-Token")
    $response.Headers.Add("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
    $response.ContentLength64 = $bytes.Length
    $response.OutputStream.Write($bytes, 0, $bytes.Length)
    $response.OutputStream.Close()
}

# Helper: Read Request Body as String
function Get-RequestBody($request) {
    $reader = New-Object System.IO.StreamReader($request.InputStream, [System.Text.Encoding]::UTF8)
    $body = $reader.ReadToEnd()
    $reader.Close()
    return $body
}

# Helper: Rebuild Sitemap
function Update-SitemapXml() {
    $htmlFiles = Get-ChildItem -Path $workspace -Filter *.html | Where-Object { $_.Name -ne "admin.html" -and $_.Name -ne "login.html" }
    $today = (Get-Date).ToString("yyyy-MM-dd")
    
    $xml = @'
<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"
        xmlns:image="http://www.google.com/schemas/sitemap-image/1.1">
'@

    foreach ($f in $htmlFiles) {
        $loc = if ($f.Name -eq "index.html") { "https://gstcalculator.in/" } else { "https://gstcalculator.in/$($f.Name)" }
        $prio = if ($f.Name -eq "index.html") { "1.0" } elseif ($f.Name -match "rates|formulas|finder") { "0.9" } else { "0.8" }
        
        $xml += @"

  <url>
    <loc>$loc</loc>
    <lastmod>$today</lastmod>
    <changefreq>weekly</changefreq>
    <priority>$prio</priority>
    <image:image>
      <image:loc>https://gstcalculator.in/logo.png</image:loc>
      <image:title>GST Calculator</image:title>
    </image:image>
  </url>
"@
    }

    # Add dynamic blog posts
    $blogsData = Get-BlogsData
    if ($blogsData.posts) {
        foreach ($p in $blogsData.posts) {
            $blogLoc = "https://gstcalculator.in/blog-post.html?post=$($p.slug)"
            $cleanTitle = $p.title -replace '&', '&amp;' -replace '<', '&lt;' -replace '>', '&gt;'
            $imgLoc = if ($p.featuredImage) { "https://gstcalculator.in/$($p.featuredImage)" } else { "https://gstcalculator.in/logo.png" }
            $xml += @"

  <url>
    <loc>$blogLoc</loc>
    <lastmod>$today</lastmod>
    <changefreq>weekly</changefreq>
    <priority>0.8</priority>
    <image:image>
      <image:loc>$imgLoc</image:loc>
      <image:title>$cleanTitle</image:title>
    </image:image>
  </url>
"@
        }
    }
    
    $xml += "`n`n</urlset>`n"
    $sitemapPath = Join-Path $workspace "sitemap.xml"
    [System.IO.File]::WriteAllText($sitemapPath, $xml, [System.Text.Encoding]::UTF8)
}

# Helper: Get Blogs Data
function Get-BlogsData() {
    $dataFile = Join-Path $workspace "blogs-data.json"
    if (Test-Path $dataFile) {
        $json = [System.IO.File]::ReadAllText($dataFile, [System.Text.Encoding]::UTF8)
        return $json | ConvertFrom-Json
    }
    return @{ categories = @(); tags = @(); posts = @() }
}

# Helper: Save Blogs Data
function Save-BlogsData($data) {
    $dataFile = Join-Path $workspace "blogs-data.json"
    $backupDir = Join-Path $workspace "backups"
    if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }
    if (Test-Path $dataFile) {
        $stamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
        Copy-Item -Path $dataFile -Destination (Join-Path $backupDir "blogs-data.$stamp.bak") -Force
    }
    $json = $data | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($dataFile, $json, [System.Text.Encoding]::UTF8)
}

# Helper: Get Footer Data
function Get-FooterData() {
    $dataFile = Join-Path $workspace "footer-data.json"
    if (Test-Path $dataFile) {
        $json = [System.IO.File]::ReadAllText($dataFile, [System.Text.Encoding]::UTF8)
        return $json | ConvertFrom-Json
    }
    return @{}
}

# Helper: Generate Footer HTML Markup
function Generate-FooterHtml($data) {
    $about = $data.about
    $aboutLogo = if ($about.logo) { $about.logo } else { "logo-dark.png" }
    $aboutLogoAlt = if ($about.logoAlt -and $about.logoAlt.ToLower().Contains("gst calculator")) { $about.logoAlt } else { "gst calculator" }
    $col2 = $data.col2
    $col3 = $data.col3
    $col4 = $data.col4
    $bottom = $data.bottom

    $col2Links = ""
    if ($col2.links) {
        foreach ($l in $col2.links) {
            $col2Links += "                        <li><a href=""$($l.url)"">$($l.label)</a></li>`n"
        }
    }

    $col3Links = ""
    if ($col3.links) {
        foreach ($l in $col3.links) {
            $col3Links += "                        <li><a href=""$($l.url)"">$($l.label)</a></li>`n"
        }
    }

    $col4Content = ""
    if ($col4.description) {
        $col4Content += "                    <p style=""margin-bottom: 0.75rem; color: #cbd5e1; font-size: 0.875rem;"">$($col4.description)</p>`n"
    }
    if ($col4.links) {
        foreach ($l in $col4.links) {
            $btnClass = if ($l.type -eq "secondary") { "btn-secondary" } else { "btn-primary" }
            $targetAttr = if ($l.target) { " target=""$($l.target)"" rel=""noopener noreferrer""" } else { "" }
            $col4Content += "                    <a href=""$($l.url)""$targetAttr class=""$btnClass"" style=""width: 100%; justify-content: center; margin-bottom: 0.5rem; text-decoration: none;"">$($l.label)</a>`n"
        }
    }

    $bottomLinks = @()
    if ($bottom.links) {
        foreach ($l in $bottom.links) {
            $bottomLinks += "<a href=""$($l.url)"">$($l.label)</a>"
        }
    }
    $bottomLinksHtml = $bottomLinks -join " &bull; "

    $disclaimerHtml = ""
    if ($bottom.disclaimer) {
        $disclaimerHtml = "`n            <div class=""footer-disclaimer"">`n                <strong>Disclaimer:</strong> $($bottom.disclaimer)`n            </div>"
    }

    $html = @"
    <!-- Site Footer with External and Internal Links -->
    <footer class="site-footer">
        <div class="container">
            <div class="footer-grid">
                
                <div class="footer-col">
                    <a href="index.html" style="display: inline-block; margin-bottom: 0.75rem; text-decoration: none;" title="GST Calculator Home">
                        <img src="$aboutLogo" alt="$aboutLogoAlt" class="footer-logo" width="160" height="48" onerror="this.src='logo-dark.png'">
                    </a>
                    <h4>$($about.title)</h4>
                    <p style="margin-bottom: 1rem; color: #cbd5e1;">
                        $($about.description)
                    </p>
                    <div class="footer-contact-info">
                        <p><strong>Standards:</strong> $($about.standards)</p>
                        <p><strong>Scope:</strong> $($about.scope)</p>
                        <p><strong>Jurisdiction:</strong> $($about.jurisdiction)</p>
                    </div>
                </div>

                <div class="footer-col">
                    <h4>$($col2.title)</h4>
                    <ul class="footer-links">
$col2Links                    </ul>
                </div>

                <div class="footer-col">
                    <h4>$($col3.title)</h4>
                    <ul class="footer-links">
$col3Links                    </ul>
                </div>

                <div class="footer-col">
                    <h4>$($col4.title)</h4>
$col4Content                </div>

            </div>

            <div class="footer-bottom">
                <div>$($bottom.copyright)</div>
                <div class="footer-bottom-links">
                    $bottomLinksHtml
                </div>
            </div>$disclaimerHtml
        </div>
    </footer>
"@
    return $html
}

# Helper: Save Footer Data and Sync to HTML Pages
function Save-FooterData($data, $syncPages = $true) {
    $dataFile = Join-Path $workspace "footer-data.json"
    $backupDir = Join-Path $workspace "backups"
    if (-not (Test-Path $backupDir)) { New-Item -ItemType Directory -Path $backupDir | Out-Null }
    if (Test-Path $dataFile) {
        $stamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
        Copy-Item -Path $dataFile -Destination (Join-Path $backupDir "footer-data.$stamp.bak") -Force
    }
    $json = $data | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText($dataFile, $json, [System.Text.Encoding]::UTF8)

    if ($syncPages) {
        $footerHtml = Generate-FooterHtml $data
        $htmlFiles = Get-ChildItem -Path $workspace -Filter *.html | Where-Object { $_.Name -ne "admin.html" -and $_.Name -ne "login.html" }
        foreach ($f in $htmlFiles) {
            $content = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
            if ($content -match '<footer class="site-footer">[\s\S]*?</footer>') {
                $updated = $content -replace '<footer class="site-footer">[\s\S]*?</footer>', $footerHtml.Trim()
                [System.IO.File]::WriteAllText($f.FullName, $updated, [System.Text.Encoding]::UTF8)
            }
        }
    }
}

# Helper: Format Bytes to human readable (KB, MB)
function Format-FileSize($bytes) {
    if ($bytes -ge 1GB) { return [string]::Format("{0:0.##} GB", $bytes / 1GB) }
    if ($bytes -ge 1MB) { return [string]::Format("{0:0.##} MB", $bytes / 1MB) }
    if ($bytes -ge 1KB) { return [string]::Format("{0:0.##} KB", $bytes / 1KB) }
    return "$bytes B"
}

# Helper: Classify Media Category
function Get-MediaCategory($ext) {
    switch ($ext.ToLower()) {
        { $_ -in @(".png", ".jpg", ".jpeg", ".webp", ".svg", ".gif", ".ico", ".bmp", ".avif") } { return "image" }
        { $_ -in @(".pdf") } { return "pdf" }
        { $_ -in @(".mp3", ".wav", ".ogg", ".m4a", ".aac") } { return "audio" }
        { $_ -in @(".mp4", ".webm", ".ogv", ".mov") } { return "video" }
        default { return "other" }
    }
}

# Helper: Get All Media Files (from uploads and root media)
function Get-MediaFilesList() {
    $uploads = Join-Path $workspace "uploads"
    if (-not (Test-Path $uploads)) {
        New-Item -ItemType Directory -Path $uploads | Out-Null
    }

    $files = Get-ChildItem -Path $uploads -File -Recurse | Where-Object { $_.Name -notmatch "^\." }
    $mediaList = @()

    foreach ($f in $files) {
        $ext = $f.Extension.ToLower()
        $category = Get-MediaCategory $ext
        $rel = $f.FullName.Substring($workspace.Length).TrimStart('\', '/') -replace '\\', '/'
        
        $mediaList += @{
            name          = $f.Name
            url           = $rel
            fullUrl       = "http://localhost:$port/$rel"
            extension     = $ext
            category      = $category
            size          = $f.Length
            formattedSize = (Format-FileSize $f.Length)
            lastModified  = $f.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
            timestamp     = [int64](($f.LastWriteTime.ToUniversalTime() - (Get-Date "1970-01-01")).TotalSeconds)
        }
    }

    return @($mediaList | Sort-Object timestamp -Descending)
}

# Main Request Loop
while ($listener.IsListening) {
    try {
        $context = $listener.GetContext()
        $request = $context.Request
        $response = $context.Response

        $urlPath = $request.Url.AbsolutePath
        $method = $request.HttpMethod

        # Handle CORS Preflight
        if ($method -eq "OPTIONS") {
            $response.StatusCode = 204
            $response.Headers.Add("Access-Control-Allow-Origin", "*")
            $response.Headers.Add("Access-Control-Allow-Headers", "Content-Type, Authorization, X-Admin-Token")
            $response.Headers.Add("Access-Control-Allow-Methods", "GET, POST, PUT, DELETE, OPTIONS")
            $response.OutputStream.Close()
            continue
        }

        # Block direct access to sensitive config files
        if ($urlPath -match "admin-config\.json|\.bak$|\.deleted$") {
            $response.StatusCode = 403
            $bytes = [System.Text.Encoding]::UTF8.GetBytes("403 Forbidden: Protected System File")
            $response.OutputStream.Write($bytes, 0, $bytes.Length)
            $response.OutputStream.Close()
            continue
        }

        # -------------------------------------------------------------
        # AUTHENTICATION & PUBLIC API ENDPOINTS
        # -------------------------------------------------------------

        # 1. API: Server Health
        if ($urlPath -eq "/api/health") {
            Send-JsonResponse $response @{ status = "ok"; timestamp = (Get-Date).ToString("o") }
            continue
        }

        # 2. API: Login
        if ($urlPath -eq "/api/login" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            $config = Get-AdminConfig
            $providedUser = if ($payload.username) { $payload.username.Trim() } else { "" }
            $providedPass = if ($payload.password) { $payload.password } else { "" }
            $inputHash = Get-Sha256Hash $providedPass

            if ($providedUser.ToLower() -eq $config.username.ToLower() -and $inputHash -eq $config.passwordHash) {
                $sessionToken = [System.Guid]::NewGuid().ToString()
                $timeoutHours = if ($config.sessionTimeoutHours) { $config.sessionTimeoutHours } else { 12 }
                $expiresAt = (Get-Date).AddHours($timeoutHours)
                $global:ActiveSessions[$sessionToken] = $expiresAt

                Send-JsonResponse $response @{
                    success   = $true
                    token     = $sessionToken
                    username  = $config.username
                    expiresAt = $expiresAt.ToString("o")
                    message   = "Login successful!"
                }
            } else {
                Send-JsonResponse $response @{
                    success = $false
                    error   = "Invalid username or password. Please check your credentials."
                } 401
            }
            continue
        }

        # 3. API: Logout
        if ($urlPath -eq "/api/logout" -and $method -eq "POST") {
            $authHeader = $request.Headers["Authorization"]
            $token = ""
            if ($authHeader -and $authHeader.StartsWith("Bearer ")) {
                $token = $authHeader.Substring(7).Trim()
            } else {
                $token = $request.Headers["X-Admin-Token"]
            }

            if ($token -and $global:ActiveSessions.ContainsKey($token)) {
                $global:ActiveSessions.Remove($token)
            }

            Send-JsonResponse $response @{ success = $true; message = "Logged out successfully." }
            continue
        }

        # Public API: Get Blogs Data (Categories, Tags, Posts)
        if ($urlPath -eq "/api/blogs" -and $method -eq "GET") {
            $blogsData = Get-BlogsData
            Send-JsonResponse $response @{
                success    = $true
                categories = $blogsData.categories
                tags       = $blogsData.tags
                posts      = $blogsData.posts
            }
            continue
        }

        # Public API: Get Single Blog Post by slug or id
        if ($urlPath -eq "/api/blog" -and $method -eq "GET") {
            $blogsData = Get-BlogsData
            $slug = $request.QueryString["slug"]
            $id = $request.QueryString["id"]
            $post = $blogsData.posts | Where-Object { ($slug -and $_.slug -eq $slug) -or ($id -and $_.id -eq $id) } | Select-Object -First 1
            if ($post) {
                Send-JsonResponse $response @{ success = $true; post = $post }
            } else {
                Send-JsonResponse $response @{ success = $false; error = "Blog post not found" } 404
            }
            continue
        }

        # Public API: Get Footer Configuration
        if ($urlPath -eq "/api/footer" -and $method -eq "GET") {
            $footerData = Get-FooterData
            Send-JsonResponse $response @{ success = $true; footer = $footerData }
            continue
        }

        # Public API: Get Media Files List
        if ($urlPath -eq "/api/media" -and $method -eq "GET") {
            $files = Get-MediaFilesList
            Send-JsonResponse $response @{
                success = $true
                files   = $files
                total   = $files.Length
            }
            continue
        }

        # -------------------------------------------------------------
        # PROTECTED API ENDPOINTS (Token Required)
        # -------------------------------------------------------------
        if ($urlPath.StartsWith("/api/")) {
            if (-not (Test-AuthToken $request)) {
                Send-JsonResponse $response @{
                    success = $false
                    error   = "Unauthorized. Valid session token required."
                    code    = "AUTH_REQUIRED"
                } 401
                continue
            }
        }

        # 4. API: Change Password / Credentials
        if ($urlPath -eq "/api/change-password" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.currentPassword -or -not $payload.newPassword) {
                Send-JsonResponse $response @{ success = $false; error = "Both current and new password are required" } 400
                continue
            }

            $config = Get-AdminConfig
            $currentHash = Get-Sha256Hash $payload.currentPassword

            if ($currentHash -ne $config.passwordHash) {
                Send-JsonResponse $response @{ success = $false; error = "Incorrect current password" } 400
                continue
            }

            if ($payload.newPassword.Length -lt 6) {
                Send-JsonResponse $response @{ success = $false; error = "New password must be at least 6 characters" } 400
                continue
            }

            $config.passwordHash = Get-Sha256Hash $payload.newPassword
            if ($payload.newUsername) {
                $config.username = $payload.newUsername.Trim()
            }
            $config.lastPasswordChange = (Get-Date).ToString("o")

            Save-AdminConfig $config

            Send-JsonResponse $response @{
                success = $true
                message = "Admin credentials updated successfully!"
                username = $config.username
            }
            continue
        }

        # 5. API: Get List of Pages
        if ($urlPath -eq "/api/pages" -and $method -eq "GET") {
            $htmlFiles = Get-ChildItem -Path $workspace -Filter *.html
            $pagesList = @()
            
            foreach ($f in $htmlFiles) {
                $content = [System.IO.File]::ReadAllText($f.FullName, [System.Text.Encoding]::UTF8)
                
                $titleMatch = [regex]::Match($content, '<title>(.*?)</title>', 'IgnoreCase')
                $title = if ($titleMatch.Success) { $titleMatch.Groups[1].Value.Trim() } else { $f.Name }
                
                $h1Match = [regex]::Match($content, '<h1[^>]*>(.*?)</h1>', 'IgnoreCase,Singleline')
                $h1 = if ($h1Match.Success) { ($h1Match.Groups[1].Value -replace '<[^>]+>', '').Trim() } else { "" }
                
                $descMatch = [regex]::Match($content, '<meta\s+name=["'']description["'']\s+content=["''](.*?)["'']', 'IgnoreCase')
                $desc = if ($descMatch.Success) { $descMatch.Groups[1].Value.Trim() } else { "" }

                $isCore = ($f.Name -in @("index.html", "gst-rates.html", "gst-formulas.html", "hsn-sac-finder.html", "gst-guide.html", "blog.html", "faq.html"))
                $isAdmin = ($f.Name -eq "admin.html")

                $pagesList += @{
                    name         = $f.Name
                    title        = $title
                    h1           = $h1
                    description  = $desc
                    size         = $f.Length
                    lastModified = $f.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
                    isCore       = $isCore
                    isAdmin      = $isAdmin
                }
            }

            Send-JsonResponse $response @{ success = $true; pages = $pagesList; workspace = $workspace }
            continue
        }

        # 6. API: Get Single Page Content & Parsed Metadata
        if ($urlPath -eq "/api/page" -and $method -eq "GET") {
            $fileName = $request.QueryString["file"]
            if (-not $fileName) {
                Send-JsonResponse $response @{ success = $false; error = "Missing 'file' parameter" } 400
                continue
            }

            $cleanName = [System.IO.Path]::GetFileName($fileName)
            $filePath = Join-Path $workspace $cleanName

            if (-not (Test-Path $filePath)) {
                Send-JsonResponse $response @{ success = $false; error = "File not found: $cleanName" } 404
                continue
            }

            $rawContent = [System.IO.File]::ReadAllText($filePath, [System.Text.Encoding]::UTF8)

            # Extract Title
            $titleMatch = [regex]::Match($rawContent, '<title>(.*?)</title>', 'IgnoreCase')
            $title = if ($titleMatch.Success) { $titleMatch.Groups[1].Value.Trim() } else { "" }

            # Extract Meta Description
            $descMatch = [regex]::Match($rawContent, '<meta\s+name=["'']description["'']\s+content=["''](.*?)["'']', 'IgnoreCase')
            $description = if ($descMatch.Success) { $descMatch.Groups[1].Value.Trim() } else { "" }

            # Extract Focus Keyword
            $kwMatch = [regex]::Match($rawContent, '<meta\s+name=["'']keywords["'']\s+content=["''](.*?)["'']', 'IgnoreCase')
            $keywords = if ($kwMatch.Success) { $kwMatch.Groups[1].Value.Trim() } else { "" }

            # Extract H1
            $h1Match = [regex]::Match($rawContent, '<h1[^>]*>([\s\S]*?)</h1>', 'IgnoreCase')
            $h1Raw = if ($h1Match.Success) { $h1Match.Groups[1].Value.Trim() } else { "" }
            $h1Text = ($h1Raw -replace '<[^>]+>', '').Trim()

            # Extract Hero Description (First P)
            $heroPMatch = [regex]::Match($rawContent, '<p class=["'']hero-description["'']>([\s\S]*?)</p>', 'IgnoreCase')
            $heroP = if ($heroPMatch.Success) { $heroPMatch.Groups[1].Value.Trim() } else { "" }

            Send-JsonResponse $response @{
                success = $true
                file    = $cleanName
                content = $rawContent
                meta    = @{
                    title           = $title
                    description     = $description
                    keywords        = $keywords
                    h1              = $h1Text
                    h1Raw           = $h1Raw
                    heroDescription = $heroP
                }
            }
            continue
        }

        # 7. API: Save Page Content
        if ($urlPath -eq "/api/page/save" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.file -or -not $payload.content) {
                Send-JsonResponse $response @{ success = $false; error = "Invalid payload: 'file' and 'content' required" } 400
                continue
            }

            $cleanName = [System.IO.Path]::GetFileName($payload.file)
            $filePath = Join-Path $workspace $cleanName

            # Make an automatic timestamped backup before saving
            if (Test-Path $filePath) {
                $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
                $backupFile = Join-Path $backupDir "$cleanName.$timestamp.bak"
                Copy-Item -Path $filePath -Destination $backupFile -Force
            }

            [System.IO.File]::WriteAllText($filePath, $payload.content, [System.Text.Encoding]::UTF8)

            Send-JsonResponse $response @{
                success = $true
                message = "Page '$cleanName' saved successfully with automatic backup."
                timestamp = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
            }
            continue
        }

        # 8. API: Create New Page
        if ($urlPath -eq "/api/page/create" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.slug -or -not $payload.title) {
                Send-JsonResponse $response @{ success = $false; error = "Both 'slug' and 'title' are required" } 400
                continue
            }

            $slug = ($payload.slug.ToLower() -replace '[^a-z0-9\-]', '-').Trim('-')
            if (-not $slug.EndsWith(".html")) { $slug += ".html" }
            $newFilePath = Join-Path $workspace $slug

            if (Test-Path $newFilePath) {
                Send-JsonResponse $response @{ success = $false; error = "Page '$slug' already exists!" } 400
                continue
            }

            $title = $payload.title
            $description = if ($payload.description) { $payload.description } else { "Explore $title on GST Calculator India." }
            $h1 = if ($payload.h1) { $payload.h1 } else { "$title - GST Calculator" }
            $bodyHtml = if ($payload.content) { $payload.content } else { "<p>Content for $title will appear here.</p>" }

            # Build new HTML from standard site template
            $newHtml = @"
<!DOCTYPE html>
<html lang="en-IN" dir="ltr">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <meta http-equiv="X-UA-Compatible" content="IE=edge">
    
    <title>$title - GST Calculator</title>
    <meta name="title" content="$title - GST Calculator">
    <meta name="description" content="$description">
    <meta name="keywords" content="gst calculator, $(($slug -replace '\.html','' -replace '-',' '))">
    <meta name="author" content="Tax Editorial & Compliance Team">
    <meta name="robots" content="index, follow">
    <link rel="canonical" href="https://gstcalculator.in/$slug">

    <!-- Favicon & Touch Icons -->
    <link rel="icon" type="image/x-icon" href="favicon.ico">
    <link rel="icon" type="image/svg+xml" href="favicon.svg">
    <link rel="icon" type="image/png" sizes="32x32" href="favicon-32x32.png">
    <link rel="icon" type="image/png" sizes="16x16" href="favicon-16x16.png">
    <link rel="apple-touch-icon" sizes="180x180" href="apple-touch-icon.png">
    <link rel="manifest" href="site.webmanifest">
    <meta name="theme-color" content="#0f766e">

    <!-- Fonts & Icons -->
    <link rel="preconnect" href="https://fonts.googleapis.com">
    <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700;800&family=JetBrains+Mono:wght@400;600&display=swap" rel="stylesheet">
    
    <!-- CSS Stylesheet -->
    <link rel="stylesheet" href="style.css?v=3.3">
</head>
<body>

    <!-- Header Top Utility Bar -->
    <aside class="header-top-bar" aria-label="Official Compliance & Status Bar">
        <div class="container">
            <div class="top-bar-badge">
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"></path></svg>
                CBIC Statutory Knowledge Base
            </div>
            <div class="top-bar-contact">
                <span>Official Portals:</span>
                <a href="https://gstcouncil.gov.in/" target="_blank" rel="noopener noreferrer" style="color: #ffffff; text-decoration: underline;">GST Council ↗</a>
                <a href="https://www.gst.gov.in" target="_blank" rel="noopener noreferrer" style="color: #93c5fd; text-decoration: underline;">GST Portal ↗</a>
            </div>
        </div>
    </aside>

    <!-- Main Navigation Header -->
    <header class="site-header">
        <div class="container">
            <nav class="navbar" aria-label="Main Navigation">
                <a href="index.html" class="brand-wrapper" style="text-decoration: none;" title="Go to GST Calculator Home">
                    <img src="logo.png" alt="gst calculator" class="site-logo logo-light" width="168" height="51">
                    <img src="logo-dark.png" alt="gst calculator" class="site-logo logo-dark" width="168" height="51">
                </a>

                <ul class="nav-links">
                    <li><a href="index.html">Calculator</a></li>
                    <li><a href="gst-rates.html">Rate Slabs</a></li>
                    <li><a href="gst-formulas.html">Formulas</a></li>
                    <li><a href="hsn-sac-finder.html">HSN Finder</a></li>
                    <li><a href="gst-guide.html">GST Guide</a></li>
                    <li class="nav-dropdown">
                        <a href="blog.html" class="dropdown-trigger" aria-haspopup="true" aria-expanded="false">
                            Blog <span class="dropdown-arrow">▾</span>
                        </a>
                        <ul class="dropdown-menu">
                            <li><a href="tds-rate-chart-2026-27.html">TDS Rate Chart 2026-27 (FY 2026-27)</a></li>
                            <li><a href="epfo-new-rules-2026-epf-wage-ceiling-hiked-to-rs-25000.html">EPFO New Rules 2026: EPF Wage Ceiling Hiked to Rs 25000</a></li>
                            <li><a href="tds-mismatch-capital-gains-error-wrong-forms-income-tax-act.html">TDS Mismatch, Capital gains Error &amp; Wrong Forms: 3 Risks Under Income Tax Act 2025</a></li>
                            <li class="dropdown-divider"></li>
                            <li><a href="blog.html" class="dropdown-view-all">View All Blog Articles &amp; Case Studies →</a></li>
                        </ul>
                    </li>
                    <li><a href="faq.html">FAQs</a></li>
                </ul>

                <div class="nav-actions">
                    <a href="index.html" class="btn-primary">Open Calculator</a>
                    <button class="mobile-menu-toggle" id="mobileMenuToggle" aria-label="Toggle Navigation Menu" aria-expanded="false" title="Menu">
                        <span class="bar"></span>
                        <span class="bar"></span>
                        <span class="bar"></span>
                    </button>
                </div>
            </nav>
        </div>
    </header>

    <main>
        <section class="hero-section">
            <div class="container">
                <header class="hero-header">
                    <div class="hero-badge">Verified Tax Knowledge</div>
                    <h1 class="hero-title">$h1</h1>
                    <p class="hero-description">
                        <strong>GST calculator</strong> reference for $title. $description
                    </p>
                </header>
            </div>
        </section>

        <section class="content-hub container">
            <article class="content-block">
                <h2>Overview: $title</h2>
                <div class="page-body-content">
                    $bodyHtml
                </div>
            </article>

            <!-- Call to Action Banner -->
            <div class="consultation-banner">
                <h3 class="consultation-title">Ensure 100% Tax Accuracy with our GST Calculator</h3>
                <p class="consultation-subtitle">Calculate inclusive and exclusive prices with instant CBIC compliance.</p>
                <div class="consultation-actions">
                    <a href="index.html" class="btn-primary" style="background: #ffffff; color: #042f2e;">Use Online GST Calculator</a>
                    <a href="faq.html" class="btn-primary" style="background: rgba(255,255,255,0.2); color: #ffffff;">Browse FAQs →</a>
                </div>
            </div>
        </section>
    </main>

    <!-- Site Footer -->
    <footer class="site-footer">
        <div class="container">
            <div class="footer-grid">
                <div class="footer-col">
                    <a href="index.html" style="display: inline-block; margin-bottom: 0.75rem; text-decoration: none;">
                        <img src="logo-dark.png" alt="gst calculator" class="footer-logo" width="160" height="48">
                    </a>
                    <h4>GST Calculator India</h4>
                    <p style="margin-bottom: 1rem; color: #cbd5e1;">
                        Dedicated indirect tax calculation utility helping Indian businesses navigate GST with 100% mathematical accuracy.
                    </p>
                </div>
                <div class="footer-col">
                    <h4>Separate Pages</h4>
                    <ul class="footer-links">
                        <li><a href="index.html">Online GST Calculator</a></li>
                        <li><a href="gst-rates.html">Rate Slabs (0%-28%)</a></li>
                        <li><a href="gst-formulas.html">Calculation Formulas</a></li>
                        <li><a href="hsn-sac-finder.html">HSN / SAC Code Finder</a></li>
                        <li><a href="gst-guide.html">Dual GST Comprehensive Guide</a></li>
                        <li><a href="blog.html">Blog &amp; Case Studies</a></li>
                        <li><a href="faq.html">Tax FAQs</a></li>
                    </ul>
                </div>
                <div class="footer-col">
                    <h4>Government Portals</h4>
                    <a href="https://www.gst.gov.in" target="_blank" rel="noopener noreferrer" class="btn-primary" style="width: 100%; justify-content: center; margin-bottom: 0.5rem;">Official GST Portal ↗</a>
                    <a href="https://cbic-gst.gov.in" target="_blank" rel="noopener noreferrer" class="btn-secondary" style="width: 100%; justify-content: center;">CBIC GST Portal ↗</a>
                </div>
            </div>
            <div class="footer-bottom">
                <div>&copy; 2026 GST Calculator India. All rights reserved.</div>
            </div>
        </div>
    </footer>

    <script src="app.js?v=3.3"></script>
</body>
</html>
"@

            [System.IO.File]::WriteAllText($newFilePath, $newHtml, [System.Text.Encoding]::UTF8)

            Update-SitemapXml

            Send-JsonResponse $response @{
                success = $true
                file    = $slug
                message = "New page '$slug' created and sitemap.xml updated!"
            }
            continue
        }

        # 9. API: Delete Page
        if ($urlPath -eq "/api/page/delete" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.file) {
                Send-JsonResponse $response @{ success = $false; error = "Missing 'file' parameter" } 400
                continue
            }

            $cleanName = [System.IO.Path]::GetFileName($payload.file)
            
            $coreFiles = @("index.html", "gst-rates.html", "gst-formulas.html", "hsn-sac-finder.html", "gst-guide.html", "blog.html", "faq.html", "admin.html")
            if ($cleanName -in $coreFiles -and -not $payload.force) {
                Send-JsonResponse $response @{
                    success = $false
                    error = "Protected Core Page: Cannot delete '$cleanName'. Core pages are essential to site operation."
                } 403
                continue
            }

            $filePath = Join-Path $workspace $cleanName
            if (-not (Test-Path $filePath)) {
                Send-JsonResponse $response @{ success = $false; error = "File not found: $cleanName" } 404
                continue
            }

            $timestamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
            $trashFile = Join-Path $trashDir "$cleanName.$timestamp.deleted"
            Move-Item -Path $filePath -Destination $trashFile -Force

            Update-SitemapXml

            Send-JsonResponse $response @{
                success = $true
                message = "Page '$cleanName' moved to trash backup. Sitemap updated."
            }
            continue
        }

        # 10. API: Rebuild Sitemap
        if ($urlPath -eq "/api/rebuild-sitemap" -and $method -eq "POST") {
            Update-SitemapXml
            Send-JsonResponse $response @{ success = $true; message = "sitemap.xml rebuilt successfully with all active pages." }
            continue
        }

        # 11. API: Get Backups List
        if ($urlPath -eq "/api/backups" -and $method -eq "GET") {
            $backups = Get-ChildItem -Path $backupDir -Filter *.bak | Sort-Object LastWriteTime -Descending | Select-Object -First 30
            $list = foreach ($b in $backups) {
                @{
                    name         = $b.Name
                    size         = $b.Length
                    lastModified = $b.LastWriteTime.ToString("yyyy-MM-dd HH:mm:ss")
                }
            }
            Send-JsonResponse $response @{ success = $true; backups = $list }
            continue
        }

        # 12. API: Restore Backup
        if ($urlPath -eq "/api/restore-backup" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.backupName) {
                Send-JsonResponse $response @{ success = $false; error = "Missing backupName" } 400
                continue
            }

            $backupFile = Join-Path $backupDir ([System.IO.Path]::GetFileName($payload.backupName))
            if (-not (Test-Path $backupFile)) {
                Send-JsonResponse $response @{ success = $false; error = "Backup file not found" } 404
                continue
            }

            $origName = [regex]::Match($payload.backupName, '^(.*?\.html)\.').Groups[1].Value
            if (-not $origName) {
                Send-JsonResponse $response @{ success = $false; error = "Could not parse original file name from backup" } 400
                continue
            }

            $targetPath = Join-Path $workspace $origName
            Copy-Item -Path $backupFile -Destination $targetPath -Force

            Send-JsonResponse $response @{ success = $true; message = "Restored '$origName' from backup '$($payload.backupName)'." }
            continue
        }

        # 13. API: Save/Create/Update Blog Post
        if ($urlPath -eq "/api/blog/save" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json
            
            if (-not $payload.title) {
                Send-JsonResponse $response @{ success = $false; error = "Post title is required" } 400
                continue
            }

            $blogsData = Get-BlogsData
            $slug = if ($payload.slug) { $payload.slug.Trim() } else { ($payload.title.ToLower() -replace '[^a-z0-9]+', '-').Trim('-') }
            $id = if ($payload.id) { $payload.id } else { "post-" + [System.Guid]::NewGuid().ToString().Substring(0, 8) }

            $existingIndex = -1
            for ($i = 0; $i -lt $blogsData.posts.Count; $i++) {
                if ($blogsData.posts[$i].id -eq $id -or $blogsData.posts[$i].slug -eq $slug) {
                    $existingIndex = $i
                    break
                }
            }

            $postObj = @{
                id            = $id
                slug          = $slug
                title         = $payload.title
                excerpt       = if ($payload.excerpt) { $payload.excerpt } else { "" }
                category      = if ($payload.category) { $payload.category } else { "General" }
                tags          = if ($payload.tags) { @($payload.tags) } else { @("gst calculator") }
                featuredImage = if ($payload.featuredImage) { $payload.featuredImage } else { "images/blog-itc-recovery.svg" }
                author        = if ($payload.author) { $payload.author } else { "Indirect Tax Advisory Desk" }
                date          = if ($payload.date) { $payload.date } else { (Get-Date).ToString("MMMM d, yyyy") }
                readTime      = if ($payload.readTime) { $payload.readTime } else { "5 min read" }
                featured      = if ($null -ne $payload.featured) { [bool]$payload.featured } else { $true }
                views         = if ($payload.views) { [int]$payload.views } else { 100 }
                content       = if ($payload.content) { $payload.content } else { "" }
            }

            $postsList = [System.Collections.ArrayList]@($blogsData.posts)
            if ($existingIndex -ge 0) {
                $postsList[$existingIndex] = $postObj
            } else {
                $postsList.Insert(0, $postObj)
            }

            $catsList = [System.Collections.ArrayList]@($blogsData.categories)
            if ($postObj.category -and -not ($catsList -contains $postObj.category)) {
                $catsList.Add($postObj.category) | Out-Null
            }

            $tagsList = [System.Collections.ArrayList]@($blogsData.tags)
            foreach ($t in $postObj.tags) {
                if ($t -and -not ($tagsList -contains $t)) {
                    $tagsList.Add($t) | Out-Null
                }
            }

            $updatedData = @{
                categories = $catsList
                tags       = $tagsList
                posts      = $postsList
            }

            Save-BlogsData $updatedData
            Send-JsonResponse $response @{ success = $true; message = "Blog post saved successfully!"; post = $postObj }
            continue
        }

        # 14. API: Delete Blog Post
        if ($urlPath -eq "/api/blog/delete" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.id -and -not $payload.slug) {
                Send-JsonResponse $response @{ success = $false; error = "Post ID or slug required" } 400
                continue
            }

            $blogsData = Get-BlogsData
            $filteredPosts = @($blogsData.posts | Where-Object { $_.id -ne $payload.id -and $_.slug -ne $payload.slug })

            $updatedData = @{
                categories = $blogsData.categories
                tags       = $blogsData.tags
                posts      = $filteredPosts
            }

            Save-BlogsData $updatedData
            Send-JsonResponse $response @{ success = $true; message = "Blog post deleted successfully." }
            continue
        }

        # 15. API: Update Categories List
        if ($urlPath -eq "/api/blog/categories" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.categories) {
                Send-JsonResponse $response @{ success = $false; error = "Categories array required" } 400
                continue
            }

            $blogsData = Get-BlogsData
            $blogsData.categories = @($payload.categories)
            Save-BlogsData $blogsData

            Send-JsonResponse $response @{ success = $true; message = "Categories updated successfully!"; categories = $blogsData.categories }
            continue
        }

        # 16. API: Update Tags List
        if ($urlPath -eq "/api/blog/tags" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.tags) {
                Send-JsonResponse $response @{ success = $false; error = "Tags array required" } 400
                continue
            }

            $blogsData = Get-BlogsData
            $blogsData.tags = @($payload.tags)
            Save-BlogsData $blogsData

            Send-JsonResponse $response @{ success = $true; message = "Tags updated successfully!"; tags = $blogsData.tags }
            continue
        }

        # 17. API: Save Footer Configuration and Sync Across Pages
        if ($urlPath -eq "/api/footer/save" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.about -or -not $payload.col2) {
                Send-JsonResponse $response @{ success = $false; error = "Invalid footer payload structure" } 400
                continue
            }

            Save-FooterData $payload $true

            Send-JsonResponse $response @{
                success = $true
                message = "Footer configuration saved and synchronized across all website pages!"
                footer  = $payload
            }
            continue
        }

        # 18. API: Upload Media File (Images, PDF, Audio MP3, Video MP4)
        if ($urlPath -eq "/api/media/upload" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            if (-not $payload.filename -or (-not $payload.data -and -not $payload.base64)) {
                Send-JsonResponse $response @{ success = $false; error = "Missing filename or data payload" } 400
                continue
            }

            $origName = [System.IO.Path]::GetFileName($payload.filename)
            $ext = [System.IO.Path]::GetExtension($origName).ToLower()
            $baseName = [System.IO.Path]::GetFileNameWithoutExtension($origName)

            # Sanitize name
            $cleanBase = ($baseName -replace '[^a-zA-Z0-9_\-]', '-').Trim('-').ToLower()
            if (-not $cleanBase) { $cleanBase = "media-file" }

            # Block dangerous executable extensions
            $dangerous = @(".exe", ".bat", ".cmd", ".ps1", ".vbs", ".sh", ".msi", ".dll", ".scr", ".com", ".pif")
            if ($ext -in $dangerous) {
                Send-JsonResponse $response @{ success = $false; error = "Executable files are prohibited for security." } 400
                continue
            }

            $uploadsDir = Join-Path $workspace "uploads"
            if (-not (Test-Path $uploadsDir)) { New-Item -ItemType Directory -Path $uploadsDir | Out-Null }

            $targetName = "$cleanBase$ext"
            $targetPath = Join-Path $uploadsDir $targetName

            # If file exists and not overwrite, append timestamp
            if ((Test-Path $targetPath) -and (-not $payload.overwrite)) {
                $stamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
                $targetName = "$cleanBase-$stamp$ext"
                $targetPath = Join-Path $uploadsDir $targetName
            }

            $dataStr = if ($payload.data) { $payload.data } else { $payload.base64 }
            if ($dataStr -match '^data:[^;]+;base64,(.*)$') {
                $dataStr = $matches[1]
            }

            try {
                $bytes = [System.Convert]::FromBase64String($dataStr)
                [System.IO.File]::WriteAllBytes($targetPath, $bytes)

                $savedItem = @{
                    name          = $targetName
                    url           = "uploads/$targetName"
                    fullUrl       = "http://localhost:$port/uploads/$targetName"
                    extension     = $ext
                    category      = (Get-MediaCategory $ext)
                    size          = $bytes.Length
                    formattedSize = (Format-FileSize $bytes.Length)
                    lastModified  = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss")
                }

                Send-JsonResponse $response @{
                    success = $true
                    message = "File '$targetName' uploaded successfully!"
                    file    = $savedItem
                }
            } catch {
                Send-JsonResponse $response @{ success = $false; error = "Upload failed: $($_.Exception.Message)" } 500
            }
            continue
        }

        # 19. API: Delete Media File
        if ($urlPath -eq "/api/media/delete" -and $method -eq "POST") {
            $body = Get-RequestBody $request
            $payload = $body | ConvertFrom-Json

            $rawTarget = if ($payload.filename) { $payload.filename } else { $payload.path }
            if (-not $rawTarget) {
                Send-JsonResponse $response @{ success = $false; error = "File name or path required" } 400
                continue
            }

            # Prevent directory traversal
            $fileName = [System.IO.Path]::GetFileName($rawTarget)
            $targetPath = Join-Path $workspace (Join-Path "uploads" $fileName)

            if (-not (Test-Path $targetPath)) {
                Send-JsonResponse $response @{ success = $false; error = "File '$fileName' does not exist in uploads." } 404
                continue
            }

            try {
                # Move to backups/trash with timestamp
                $trashDir = Join-Path (Join-Path $workspace "backups") "trash"
                if (-not (Test-Path $trashDir)) { New-Item -ItemType Directory -Path $trashDir | Out-Null }
                $stamp = (Get-Date).ToString("yyyyMMdd_HHmmss")
                $trashDest = Join-Path $trashDir "$fileName.$stamp.deleted"
                Move-Item -Path $targetPath -Destination $trashDest -Force

                Send-JsonResponse $response @{
                    success  = $true
                    message  = "File '$fileName' moved to trash successfully."
                    fileName = $fileName
                }
            } catch {
                Send-JsonResponse $response @{ success = $false; error = "Failed to delete file: $($_.Exception.Message)" } 500
            }
            continue
        }

        # -------------------------------------------------------------
        # STATIC FILE SERVER ROUTING
        # -------------------------------------------------------------
        $relPath = $urlPath.TrimStart('/')
        if (-not $relPath -or $relPath -eq "") { $relPath = "index.html" }
        
        $safePath = Join-Path $workspace ($relPath -replace '/', '\')
        
        if (Test-Path $safePath -PathType Leaf) {
            $ext = [System.IO.Path]::GetExtension($safePath)
            $mime = Get-MimeType $ext
            
            $fileBytes = [System.IO.File]::ReadAllBytes($safePath)
            $response.StatusCode = 200
            $response.ContentType = $mime
            $response.Headers.Add("Access-Control-Allow-Origin", "*")
            $response.Headers.Add("Cache-Control", "no-cache, no-store, must-revalidate")
            $response.Headers.Add("Pragma", "no-cache")
            $response.Headers.Add("Expires", "0")
            $response.ContentLength64 = $fileBytes.Length
            $response.OutputStream.Write($fileBytes, 0, $fileBytes.Length)
            $response.OutputStream.Close()
        } else {
            $notFoundMsg = "404 Not Found: $urlPath"
            $bytes = [System.Text.Encoding]::UTF8.GetBytes($notFoundMsg)
            $response.StatusCode = 404
            $response.ContentType = "text/plain; charset=utf-8"
            $response.ContentLength64 = $bytes.Length
            $response.OutputStream.Write($bytes, 0, $bytes.Length)
            $response.OutputStream.Close()
        }

    } catch {
        Write-Host "Server Error: $($_.Exception.Message)" -ForegroundColor Red
        if ($response -and $response.OutputStream) {
            try { $response.OutputStream.Close() } catch {}
        }
    }
}
