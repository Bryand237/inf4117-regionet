# Laboratoire 0 : préparer la plateforme

**Durée prévue :** 60 min · **Date :** `08/12/2026` · **Statut :** `terminé`

## Objectif

Avoir des nœuds qui démarrent dans GNS3, avec le **MPLS actif dans le noyau Linux**.

Tous les nœuds du projet (routeurs, clients, serveur, passerelles) sont des conteneurs Docker construits à partir d'une seule image. Les conteneurs partagent le noyau de la machine hôte : c'est lui qui fait le MPLS, donc le noyau doit avoir les modules MPLS chargés.

## Environnement

| Élément | Valeur |
|---|---|
| Système hôte | Ubuntu `Ubuntu 24.04.5 LTS` |
| Version du noyau | `7.0.0-44-generic` |
| GNS3 | `2.2.63`, serveur local (sans GNS3 VM) |
| Docker | `29.1.3` |

## Étape 1 : charger les modules MPLS du noyau

```bash
sudo modprobe mpls_router mpls_gso mpls_iptunnel
lsmod | grep mpls
```

Résultat attendu : les trois modules `mpls_router`, `mpls_iptunnel` et `mpls_gso` apparaissent.

Pour les recharger automatiquement à chaque démarrage de la machine :

```bash
sudo mkdir -p /etc/modules-load.d
printf 'mpls_router\nmpls_gso\nmpls_iptunnel\n' | sudo tee /etc/modules-load.d/mpls.conf
cat /etc/modules-load.d/mpls.conf
```

**Résultat obtenu :** `<coller ici la sortie de lsmod | grep mpls>`

## Étape 2 : construire l'image unique du TP

L'image contient FRR (routage), strongSwan (IPsec) et les outils réseau. Les deux fichiers sont dans [`docker/`](../docker/).

`docker/Dockerfile` :

```dockerfile
FROM frrouting/frr:latest
RUN apk add --no-cache strongswan iproute2 iputils tcpdump bash \
 && sed -i -E 's/^(bgpd|ospfd|ldpd|nhrpd)=no/\1=yes/' /etc/frr/daemons
COPY mpls-init.sh /usr/local/bin/mpls-init.sh
RUN chmod +x /usr/local/bin/mpls-init.sh
```

`docker/mpls-init.sh` :

```sh
#!/bin/sh
sysctl -w net.ipv4.ip_forward=1
sysctl -w net.ipv4.tcp_l3mdev_accept=1
sysctl -w net.mpls.platform_labels=1048575
for d in /proc/sys/net/mpls/conf/*; do echo 1 > "$d/input"; done
```

Construction :

```bash
cd docker
docker build -t inf4117-lab .
docker images | grep inf4117-lab
```

Ce que fait chaque ligne :

- `FROM frrouting/frr:latest` : on part de l'image officielle de FRR.
- `apk add ...` : on ajoute strongSwan et les outils réseau (`ip`, `ping` complet, `tcpdump`).
- `sed ... /etc/frr/daemons` : on active les démons FRR utilisés dans le projet (BGP, OSPF, LDP, NHRP).
- `mpls-init.sh` : active le routage IP et le MPLS dans le conteneur. Ce réglage est **perdu à chaque redémarrage d'un nœud** : il faut le relancer avant de configurer.

## Étape 3 : créer le modèle dans GNS3

Dans GNS3 : **Edit, Preferences, Docker containers, New**.

| Réglage | Valeur |
|---|---|
| Image | `inf4117-lab` (image existante) |
| Nombre d'adaptateurs réseau | 4 |
| Type de console | telnet |
| Volumes supplémentaires | `/etc/frr` et `/etc/swanctl` |

Les volumes servent à conserver les configurations quand un nœud redémarre.

## Étape 4 : tester avec deux nœuds

1. Créer un projet, glisser deux fois le modèle sur la zone de travail, relier les deux nœuds, puis démarrer.
2. Dans la console de chaque nœud :

```bash
mpls-init.sh
vtysh -c 'show version'
ip -M route
```

`ip -M route` doit répondre **sans erreur** (la table est vide, c'est normal à ce stade).

## Étape 5 : nommer les nœuds et créer les topologies

Le projet contient deux topologies indépendantes (voir le [README](../README.md#topologies)) :

- **Partie A** (3 nœuds) : `GW-HQ`, `INET`, `GW-BR`.
- **Partie B** (11 nœuds) : `PE1`, `PE2`, `PE3`, `P1`, `P2`, `P3`, `CE-A1`, `CE-M1`, `CE-A2`, `CE-M2`, `SRV`.

Les noms doivent être exactement ceux du tableau d'adressage.

## Contrôle

- [x] Tous les nœuds démarrent.
- [x] `ps` affiche `zebra`, `ospfd`, `bgpd` et `ldpd`.
- [x] `ls /proc/sys/net/mpls/conf` liste les interfaces.
- [x] `ip -M route` répond sans erreur.

## Preuves

Ajouter les images dans `docs/img/lab0/`.

## Problèmes rencontrés et solutions

| Symptôme | Cause | Solution |
|---|---|---|
| `/etc/modules-load.d/mpls.conf` introuvable | Dossier absent, ou chemin abîmé au copier-coller depuis le PDF (le tiret de « modules-load.d » était coupé) `<à confirmer>` | `sudo mkdir -p /etc/modules-load.d`, puis retaper la commande à la main |

## Ce que j'ai appris

- Les conteneurs Docker partagent le noyau de l'hôte : le MPLS dépend donc des modules chargés sur Ubuntu.
- GNS3 sert à dessiner et démarrer la topologie ; la configuration des nœuds se fait dans leur console.
- `mpls-init.sh` doit être relancé après chaque redémarrage d'un nœud.


## Suite

[Laboratoire 1 : tunnel IPsec avec IKEv2](lab1.md)
