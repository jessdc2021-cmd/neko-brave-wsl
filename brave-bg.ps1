$brave = "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe"
while ($true) {
    $ouvert = Get-CimInstance Win32_Process -Filter "Name='brave.exe'" |
        Where-Object { $_.CommandLine -like "*C:\brave-neko*" }
    if (-not $ouvert) {
        Start-Process $brave -ArgumentList "--user-data-dir=C:\brave-neko --start-maximized --no-first-run --disable-background-mode"
    }
    Start-Sleep -Seconds 2
}