# Neko Brave — accélération vidéo sous WSL2 (D3D12 / VA-API)

Cette variante conserve l’image NVIDIA Brave de Neko et ajoute une configuration expérimentale pour WSL2 : Mesa/VA-API avec le pilote D3D12 pour le décodage matériel, et le pipeline de capture Neko avec `nvautogpuh264enc` pour l’encodage NVENC. L’ANGLE OpenGL de Brave reste activé pour le rendu ; les informations fournies montrent déjà `ANGLE ... D3D12 (NVIDIA GeForce RTX 3050)` dans `brave://gpu`.

Les bibliothèques WSL (`libd3d12.so`, `libd3d12core.so`, `libdxcore.so`) sont fournies par l’installation WSL côté hôte, et ne sont pas disponibles comme paquets Ubuntu ordinaires. Compose monte donc le répertoire hôte `/usr/lib/wsl/lib` en lecture seule, ainsi que `/dev/dri` pour libva (en plus de `/dev/dxg`). L’image installe les bibliothèques Mesa et le pilote VA-API `d3d12` à partir d’Ubuntu. Il faut utiliser un démon Docker qui peut voir les chemins de la distribution WSL, `/dev/dxg`, et le GPU NVIDIA. Le montage de `/usr/lib/wsl/lib` est configurable via `WSL_LIB_DIR`.

## Prérequis

- Windows/WSL2 à jour, distribution WSL avec `/dev/dxg`, un périphérique DRM sous `/dev/dri` (nécessaire à l’énumération VA-API) et `/usr/lib/wsl/lib` contenant les trois bibliothèques ci-dessus. Le diagnostic transmis indiquait `drmGetDevices2() has not found any devices` : tant que `/dev/dri` ne fournit pas un nœud GPU utilisable dans WSL/le conteneur, cette configuration ne pourra pas établir le décodage VA-API.
- Docker Compose v2, et prise en charge GPU NVIDIA compatible avec le démon Docker utilisé. L’encodeur NVIDIA nécessite que les capacités GPU/encodeur soient effectivement exposées au conteneur.
- Une version de Mesa/du GPU qui annonce le profil AV1 requis par VA-API. Le décodage AV1 n’est pas garanti par la seule présence de `/dev/dxg` : contrôler `vainfo` et `brave://media-internals`.

Depuis la racine de ce dépôt, dans la distribution WSL concernée :

```sh
ls -l /dev/dxg /usr/lib/wsl/lib/libd3d12.so /usr/lib/wsl/lib/libd3d12core.so /usr/lib/wsl/lib/libdxcore.so
# Facultatif si les bibliothèques WSL se trouvent ailleurs :
export WSL_LIB_DIR=/usr/lib/wsl/lib

docker compose -f docker-compose.wsl.yaml build
```

Pour lancer la session (facultatif et uniquement lorsque vous souhaitez exécuter le conteneur) :

```sh
docker compose -f docker-compose.wsl.yaml up -d
```

Ouvrez ensuite Neko sur `http://localhost:8080` (identifiants par défaut définis dans le compose : `neko` / `admin`), puis Brave :

1. Dans `brave://gpu`, vérifiez `GL_RENDERER`. Il devrait mentionner NVIDIA via D3D12/ANGLE, plutôt qu’un moteur logiciel. Le statut global « Video Decode » seul n’atteste pas quel décodeur traite un flux.
2. Lancez une vidéo AV1 puis ouvrez `brave://media-internals`. Pour la lecture en cours, consultez `kVideoDecoderName` : il faut un décodeur VA-API/matériel (et non `Dav1dVideoDecoder`). Les profils/entrées AV1 doivent également apparaître dans `vainfo` au sein du conteneur.
3. Vérifiez les journaux (`docker compose -f docker-compose.wsl.yaml logs neko`) en cas d’échec. Pour l’encodage de la capture Neko, confirmer que le pipeline démarre avec `nvautogpuh264enc`; ce réglage ne force pas NVENC à être disponible si le démon n’a pas exposé les bibliothèques et capacités nécessaires.

Pour fermer la session :

```sh
docker compose -f docker-compose.wsl.yaml down
```

## Limites et dépannage

Les options Chromium activent `VaapiVideoDecoder` et `AcceleratedVideoDecodeLinuxGL` pour le chemin VA-API sous ANGLE/OpenGL, mais ne peuvent pas imposer un décodeur matériel si Brave, Mesa, le pilote Windows/WSL ou le profil de codec ne le supporte pas. Les capacités varient selon les versions de pilotes et de Mesa. Si `vainfo` ne liste pas AV1 `VAEntrypointVLD`, Brave pourra continuer à décoder AV1 en logiciel. Si le rendu est logiciel, vérifiez le passage du GPU au démon Docker et les bibliothèques WSL montées. Si NVENC ne démarre pas, l’encodeur peut nécessiter un démon/configuration GPU NVIDIA pris en charge et le pipeline peut échouer au lieu de basculer automatiquement.

La configuration utilise les drapeaux proposés pour VA-API (`VaapiVideoDecoder`, `VaapiIgnoreDriverChecks`) et ANGLE OpenGL (`--use-gl=angle --use-angle=gl`). Elle est expérimentale ; aucun test Windows/WSL ou décodage réel n’a été effectué lors de sa préparation.
