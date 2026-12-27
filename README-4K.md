# Neko Brave 3.2.0 — capture 1080p60 sous Docker Desktop / WSL2

Ce profil capture à **1920×1080, 60 images/s**, soit la résolution native de votre écran. L’ancien réglage capturait 3840×2160 alors que le serveur X fonctionnait réellement en 1080p à 25 Hz: le flux 4K était ensuite réduit quatre pour un dans le lecteur, avec interpolation bilinéaire, pixels supplémentaires encodés et saccades liées à la cadence. Capturer directement en 1080p évite ce suréchantillonnage puis redimensionnement: les pixels de l’image capturée correspondent aux pixels de l’écran, ce qui donne un rendu plus net et évite de dépenser du débit sur des détails inexistants.

L’encodage H.264 utilise normalement le sous-échantillonnage chromatique **4:2:0**: la luminance garde la résolution complète, tandis que les composantes de couleur ont la moitié de la résolution horizontale et verticale. C’est une propriété du format/flux H.264 en 4:2:0, pas un défaut du choix 1080p ni quelque chose que la capture 4K corrige.

## Profil et comparaison de débit

Le pipeline du compose utilise `nvautogpuh264enc preset=p5 bitrate=25000`, soit une cible de 25 000 kbit/s (25 Mbit/s, valeur de pipeline GStreamer), adaptée à un essai 1080p60 dans la plage pratique de 15–30 Mbit/s. Le débit effectif dépend du mouvement, du réseau et du contrôle de débit réellement exposé par le plugin.

Pour comparer les budgets, le nombre de bits par pixel et par image est calculé comme `bitrate / (largeur × hauteur × fps)`:

| Profil / budget illustratif | Bits/pixel/image |
|---|---:|
| 1920×1080×60 à 25 Mbit/s (ce compose) | 0,201 |
| 3840×2160×60 à 50 Mbit/s (ancien compose) | 0,101 |
| 3840×2160×60 à 25 Mbit/s (même débit que le compose actuel) | 0,050 |

Ces valeurs ne prédisent pas seules la qualité: le contenu, l’encodeur et le contrôle de débit comptent aussi. À 60 fps, 4K contient quatre fois plus de pixels que 1080p; il faut donc approximativement quatre fois plus de débit pour le même budget bits/pixel/image.

## Appliquer et contrôler

Copiez `docker-compose.wsl.yaml`, `Dockerfile.neko` et `xorg.conf` à la racine du projet. Depuis PowerShell dans ce répertoire:

```powershell
docker compose -f docker-compose.wsl.yaml config
docker compose -f docker-compose.wsl.yaml up -d --build --force-recreate neko
docker compose -f docker-compose.wsl.yaml logs -f neko
```

Le Dockerfile garde l’installation de `x11-xserver-utils`; l’entrypoint attend que XRandR réponde puis force `DUMMY0` vers `1920x1080_60`. La même chaîne de mode apparaît dans `xorg.conf` et dans la commande `xrandr`. Le `Modeline` actif utilise le timing CTA/CEA standard 1080p60, pixel clock 148,50 MHz:

```text
Modeline "1920x1080_60" 148.50 1920 2008 2052 2200 1080 1084 1089 1125 +HSync +VSync
```

Vérifiez dans les journaux qu’il n’y a pas d’erreur GStreamer, de négociation de caps ou d’initialisation NVENC; vérifiez ensuite les dimensions et la cadence reçues dans les statistiques WebRTC du client. Cette configuration de fichiers ne garantit pas à elle seule que le pilote, le GPU ou le navigateur maintienne effectivement 60 fps.

## Profil secondaire: 1440p60 ou 4K60

Un profil alternatif commenté est fourni dans `docker-compose.wsl.yaml`. Pour l’activer, il faut modifier ensemble `NEKO_DESKTOP_SCREEN`, les caps de capture (`width`, `height`), la cible `xrandr --mode` et le modèle Xorg afin qu’ils correspondent. Les timings CVT-RB à ajouter/décommenter dans la section `Monitor` de `xorg.conf` sont:

```text
# 2560×1440 à 60 Hz, CVT-RB v1 (environ 59,95 Hz)
Modeline "2560x1440_60" 241.50 2560 2608 2640 2720 1440 1443 1448 1481 +HSync -VSync
# 3840×2160 à 60 Hz, CVT-RB v1
Modeline "3840x2160_60" 533.25 3840 3888 3920 4000 2160 2163 2168 2222 +HSync -VSync
```

Il faut aussi ajouter le mode choisi à la liste `Modes` de l’écran Xorg. Gardez en tête que votre affichage physique 1080p redimensionnera tout flux supérieur; ces profils n’amélioreront pas sa netteté native. Ajustez le bitrate en fonction du réseau et du mouvement.

## ICE, NAT1TO1 et Tailscale

Le compose annonce actuellement l’adresse **`100.79.23.4`** dans `NEKO_WEBRTC_NAT1TO1`, et utilise les ports UDP 40000–40010. Cette adresse n’est utile que si elle est joignable par le client et correspond à l’adresse publique/Tailscale pertinente pour le chemin média. Pour un client sur la même machine ou le même LAN, l’adresse Tailscale annoncée peut être injoignable ou provoquer un chemin média incorrect: remplacez-la par l’IP LAN réellement joignable depuis ce client, ou retirez `NEKO_WEBRTC_NAT1TO1` pour laisser ICE découvrir le chemin. La signalisation ne prouve pas que le transport média UDP fonctionne; vérifiez l’adresse candidate utilisée et l’accessibilité des ports.

## Pipeline vidéo configuré

```text
ximagesrc display-name={display} show-pointer=false use-damage=false ! video/x-raw,width=1920,height=1080,framerate=60/1 ! queue max-size-buffers=8 leaky=downstream ! videoconvert ! video/x-raw,format=NV12 ! cudaupload ! cudaconvert ! video/x-raw(memory:CUDAMemory),format=NV12 ! nvautogpuh264enc preset=p5 bitrate=25000 ! h264parse config-interval=-1 ! video/x-h264,stream-format=byte-stream ! appsink name=appsink
```

Les éléments suivent les exemples de pipeline capture NVIDIA de Neko v3.2.0; `nvautogpuh264enc` convient à GStreamer 1.22+ et l’environnement signalé ici est GStreamer 1.24.2. `preset=p5` et `bitrate` sont des propriétés documentées pour cette famille d’encodeurs; aucun mode de contrôle de débit supplémentaire n’est imposé. La présence de l’élément et les caps réelles dépendent toutefois du plugin chargé dans l’image utilisée. Le fait que la version des paquets installés ait été rapportée comme 1.24.2 n’équivaut pas à un essai d’exécution du pipeline dans cette image avec son pilote/GPU.

## Sources et limites

- [Neko v3 capture](https://neko.m1k1o.net/docs/v3/configuration/capture) — exemples NVIDIA CUDA et pipeline personnalisé.
- [GStreamer `nvautogpuh264enc`](https://gstreamer.freedesktop.org/documentation/nvcodec/nvautogpuh264enc.html).

Les fichiers ont été modifiés et leur configuration peut être validée statiquement; aucun Docker, Xorg, GPU, pilote NVIDIA, client WebRTC, adresse LAN ou chemin Tailscale réel n’a été exécuté/testé dans cette tâche. Le débit effectif, l’application du mode XRandR et le 60 Hz doivent être confirmés sur la machine cible.
