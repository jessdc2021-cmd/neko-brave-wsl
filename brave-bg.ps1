$brave = "C:\Program Files\BraveSoftware\Brave-Browser\Application\brave.exe"
Start-Process -FilePath $brave -ArgumentList "--user-data-dir=C:\brave-neko --start-maximized --ignore-gpu-blocklist"