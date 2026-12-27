# Modifications locales — WSL2 / Brave / RTX 3050

Dépôt amont : `m1k1o/neko`, cloné localement sans publication ni push. Ces fichiers ajoutent une variante au dépôt et n’écrasent pas les images Neko standards.

## Fichiers ajoutés / modifiés

- `Dockerfile.brave-wsl` — nouvelle image dérivée de `ghcr.io/m1k1o/neko/nvidia-brave:latest`; installe libva, `vainfo`, `mesa-va-drivers` et Mesa Vulkan, sélectionne Mesa D3D12 et prévoit les chemins des bibliothèques WSL. Les bibliothèques Windows/WSL ne sont pas fabriquées ni copiées dans l’image : elles sont montées depuis l’hôte via Compose.
- `apps/brave/supervisord.wsl.conf` — nouvelle configuration de Brave : VA-API decode/encode, `VaapiIgnoreDriverChecks`, accélération vidéo, contournement de la blocklist GPU et ANGLE OpenGL pour l’affichage Mesa D3D12 observé. Le pipeline encodeur est volontairement séparé et maintenu dans Compose.
- `docker-compose.wsl.yaml` — nouveau service construit avec le Dockerfile ci-dessus, transmet `/dev/dxg`, `/dev/dri` et le répertoire de bibliothèques WSL et garde le pipeline GStreamer `cudaupload ! cudaconvert ! nvautogpuh264enc` pour l’encodeur de capture Neko.
- `README-Wsl.md` — instructions en français : prérequis, build, lancement facultatif, contrôles et limites.

Aucun code du serveur ou de la capture upstream n’a été modifié : le pipeline NVENC suit le modèle NVIDIA fourni par Neko (`examples/gpu-nvidia-browser/docker-compose.yaml`). Le chemin Brave/VA-API est une tentative d’activer le décodage matériel Linux via Mesa D3D12 dans WSL2, et non une garantie que le navigateur sélectionnera le décodeur matériel.

## Commandes exactes pour construire et contrôler

Dans la distribution WSL disposant de `/dev/dxg` et des bibliothèques listées, depuis la racine de cette copie :

```sh
ls -l /dev/dxg /usr/lib/wsl/lib/libd3d12.so /usr/lib/wsl/lib/libd3d12core.so /usr/lib/wsl/lib/libdxcore.so
docker compose -f docker-compose.wsl.yaml build
```

Puis, si l’utilisateur choisit de démarrer le conteneur :

```sh
docker compose -f docker-compose.wsl.yaml up -d
docker compose -f docker-compose.wsl.yaml exec neko vainfo --display drm
docker compose -f docker-compose.wsl.yaml logs neko
```

Dans Brave, ouvrir `brave://media-internals` pendant la lecture d’un flux AV1 et vérifier que `kVideoDecoderName` nomme un décodeur matériel/VA-API plutôt que `Dav1dVideoDecoder`. Dans `brave://gpu`, vérifier `GL_RENDERER` : attendu, un renderer ANGLE/Mesa D3D12 faisant référence à NVIDIA RTX 3050, pas un renderer logiciel. Vérifier aussi le pipeline de capture dans les journaux et confirmer le démarrage de `nvautogpuh264enc`.

## Validation effectuée et limites

- Inspection des Dockerfiles NVIDIA, de la configuration Brave, de l’exemple de pipeline NVIDIA et des définitions de capture du dépôt.
- La copie a été clonée localement ; aucun conteneur n’a été lancé, aucun système Windows n’a été modifié et rien n’a été publié.
- `docker-compose.wsl.yaml` a passé l’analyse avec PyYAML; `git diff --check` et `bash -n runtime/nvidia/entrypoint.sh` sont également réussis. `docker compose config`, le build Docker, et la vérification syntaxique avec un moteur Compose n’ont pas été exécutés (Docker CLI absent dans ce sandbox).
- Le diagnostic Brave fourni montre bien `GL_RENDERER: ANGLE (Microsoft Corporation, D3D12 (NVIDIA GeForce RTX 3050), ...)`, mais signale aussi `drmGetDevices2() has not found any devices`. Aucun nœud DRM `/dev/dri` n’était donc visible lors de ce relevé. Le Compose monte `/dev/dri` pour libva, mais le build ne peut pas créer un nœud GPU absent de l’hôte : il faut d’abord que WSL expose un nœud DRM fonctionnel. La présence effective des profils AV1 VA-API, le décodage réel, l’exposition GPU/NVENC par le démon Docker et le renderer après modifications restent à tester sur l’hôte. `mesa-va-drivers` doit fournir `d3d12_drv_video.so`, et `vainfo` doit annoncer AV1 `VAEntrypointVLD`.
