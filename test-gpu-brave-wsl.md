# Proposition NVIDIA WSL2 / Brave — test isolé

La variante proposée se trouve dans `proposition-nvidia-wsl.diff`. Elle ne change pas la branche distante. Appliquer le diff localement après validation, à la racine du dépôt, avec `git apply proposition-nvidia-wsl.diff` (ou enregistrer le nouveau Dockerfile directement). Elle suppose que le fichier `apps/brave/supervisord.wsl.conf` du dépôt existe et que le compose WSL monte `/usr/lib/wsl:/usr/lib/wsl:ro` et active `gpus: all`.

## Précontrôles — PowerShell à la racine du dépôt

```powershell
docker exec neko bash -lc 'ls -l /usr/lib/wsl/lib/libcuda.so* /usr/lib/wsl/lib/libnvcuvid.so*; nvidia-smi; command -v ffmpeg && ffmpeg -hide_banner -hwaccels; command -v vainfo && LIBVA_DRIVER_NAME=nvidia vainfo'
```

Ce diagnostic sépare la présence des bibliothèques WSL et CUDA/NVDEC des capacités compilées dans FFmpeg et de l’initialisation VA-API. Une erreur `vainfo` signifie que Brave ne pourra pas utiliser le chemin VA-API NVIDIA tant qu’un pilote VA-API (`nvidia_drv_video.so`, par exemple nvidia-vaapi-driver) ne fonctionne pas.

## Lancer le test Brave sans remplacer le Brave géré par Neko

La commande démarre un profil éphémère distinct sur l’affichage X existant et ouvre directement `brave://gpu`. Elle utilise littéralement les trois options demandées, avec les options d’isolation habituelles. Exécuter dans PowerShell; fermer la fenêtre Brave de test pour rendre la main à la commande.

```powershell
docker exec -it neko bash -lc 'export DISPLAY=:99; export LIBVA_DRIVER_NAME=nvidia; export LIBVA_DRIVERS_PATH=/usr/lib/x86_64-linux-gnu/dri; export LD_LIBRARY_PATH=/usr/lib/wsl/lib:/usr/local/cuda/lib:/usr/local/cuda/lib64:${LD_LIBRARY_PATH:-}; /usr/bin/brave-browser --no-sandbox --disable-dev-shm-usage --user-data-dir=/tmp/brave-gpu-nvidia-test --window-position=20,20 --enable-logging=stderr --v=1 --ignore-gpu-blocklist --enable-accelerated-video-decode --use-gl=angle --use-angle=gl --enable-features=VaapiOnNvidiaGPUs,VaapiIgnoreDriverChecks brave://gpu 2>&1 | tee /tmp/brave-gpu-nvidia-test.log'
```

Dans la page, relever/capturer les rubriques **Graphics Feature Status**, **Video Acceleration Information** et **Problems Detected**. Pour conserver aussi le journal :

```powershell
docker exec neko bash -lc 'grep -iE "vaapi|nvdec|cuda|gpu|video decode|angle|error|failed" /tmp/brave-gpu-nvidia-test.log | tail -100'
```

Valider « accélération vidéo » seulement si le statut des fonctions et les profils de décodage le disent effectivement accélérés (pas seulement « flag enabled »), puis lire une vidéo compatible et vérifier l’activité de décodage NVIDIA avec `nvidia-smi dmon -s u` dans un autre terminal. Ne pas confondre décodage Brave/VA-API et encodeur GStreamer NVENC du pipeline Neko.

## Limites de la proposition

- Le montage `/usr/lib/wsl` et `gpus: all` sont nécessaires; les bibliothèques NVIDIA WSL sont fournies par le pilote Windows/WSL, et ne doivent pas être installées par APT dans l’image.
- `ffmpeg` du dépôt Ubuntu peut ne pas avoir été compilé avec NVDEC. `ffmpeg -hwaccels` permet de le constater; si `cuda`/`nvdec` n’apparaît pas, l’installation du paquet seule ne crée pas cette capacité.
- `libcuda` et `libnvcuvid` n’ajoutent pas à eux seuls le backend VA-API nécessaire à Chromium/Brave. Il faut un `nvidia_drv_video.so` fonctionnel et `vainfo` sans échec. Les notes fournies décrivent une compilation de nvidia-vaapi-driver, mais terminent par `vaInitialize failed`; cette tentative n’établit donc pas que le backend est fonctionnel.
- L’option de fonctionnalité Chromium demandée `VaapiOnNvidiaGPUs` est testée telle quelle, sans garantie qu’elle soit prise en charge dans la version de Brave installée.
- Aucun redémarrage de service, changement de compose, suppression de données, ni construction d’image n’est effectué par ce test. Le profil de test et son journal restent dans `/tmp` du conteneur.
