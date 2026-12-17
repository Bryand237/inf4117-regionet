# Déclaration d'usage d'outils d'IA

Cette déclaration répond au livrable 6 du guide : indiquer l'usage d'un assistant IA et, **pour chaque configuration proposée par l'assistant, la preuve de sa vérification dans le laboratoire**.

Dernière mise à jour : 14/12/2026.

## 1. Outil utilisé

| Élément | Valeur |
|---|---|
| Assistant | Claude (Anthropic), utilisé dans l'application de chat |
| Modèle | `Sonnet 5.5 (High)` |
| Période | du 8 au 14 décembre 2026 |
| Ce qui lui a été fourni | Le guide du cas pratique (PDF), les sorties de commandes copiées depuis les consoles, des captures d'écran de Wireshark et des consoles, les fichiers du dépôt |

## 2. À quoi l'assistant a servi

- **Comprendre le sujet et le guide** : explication des notions (IKEv2, ESP, GRE, VRF, RD, RT, LDP, SR-MPLS, TI-LFA), lecture des sorties de commandes et des captures.
- **Préparer des configurations** : adaptation des commandes du guide à Ubuntu 24.04 et à FRR 8.4 (scripts shell, `swanctl.conf`, blocs `vtysh`), regroupées dans les fichiers de [`configs/`](../configs/).
- **Diagnostiquer des erreurs** à partir des sorties et captures fournies.
- **Corriger les réponses aux questions** des laboratoires : l'auteur a rédigé ses réponses, l'assistant les a corrigées et complétées.
- **Rédiger la documentation** : structure des comptes rendus ([`labs/`](../labs/)), et les documents [`limites.md`](limites.md), [`comparaison.md`](comparaison.md) et cette déclaration, à partir du contenu du dépôt.

## 3. Ce que l'assistant n'a pas fait

- **Il n'a rien exécuté.** Il n'a pas accès à la maquette : toutes les commandes ont été lancées par l'auteur, dans ses propres conteneurs. Le guide précise lui-même que ses commandes « n'ont pas été exécutées ».
- **Les résultats sont ceux de l'auteur** : sorties de commandes, captures Wireshark, captures d'écran, mesures de pertes.
- **Il n'a pas consulté les diapositives du support**, seulement le guide. Les renvois aux diapositives dans les documents viennent du guide et doivent être vérifiés par l'auteur (les champs concernés sont marqués dans les comptes rendus).

## 4. Chaîne de vérification

Aucune configuration proposée n'est considérée comme valable avant d'avoir suivi cette chaîne :

1. **Proposition** : l'assistant propose une configuration, avec le résultat attendu.
2. **Exécution** : l'auteur l'applique dans le laboratoire.
3. **Observation** : l'auteur relève la sortie d'une commande de contrôle ou une capture Wireshark.
4. **Preuve** : la sortie ou la capture est conservée dans le dépôt (compte rendu, image ou fichier `.pcapng`).
5. **Décision** : si le résultat diffère de l'attendu, la configuration ou l'explication est corrigée, et l'écart est noté (section 6 et [`limites.md`](limites.md)).

`<adapter ces cinq étapes au vocabulaire exact de la chaîne de la diapositive 46>`

## 5. Configurations proposées et preuves de vérification

| Labo | Configuration proposée par l'assistant | Vérification dans le laboratoire | Preuves dans le dépôt | Résultat |
|---|---|---|---|---|
| 0 | Installation de GNS3, Docker et Wireshark sous Ubuntu 24.04 ; modules MPLS du noyau ; création du modèle GNS3 (le `Dockerfile` et `mpls-init.sh` viennent du guide) | `lsmod \| grep mpls`, `docker images`, `vtysh -c 'show version'`, `ip -M route`, `ps` | [`labs/lab0.md`](../labs/lab0.md), [`docker/`](../docker/), `docs/img/lab0/` | Nœuds démarrés, MPLS actif. Le nom du fichier `modules-load.d` était coupé dans le PDF |
| 1 | Adressage des trois nœuds et `swanctl.conf` des deux passerelles (adaptation du guide : `start_action = none` côté GW-BR) | Ping avant tunnel (0 réponse sur 5) ; `swanctl --list-sas` (IKE_SA établie, `AES_GCM_16-256/PRF_HMAC_SHA2_256/ECP_256`) ; `ip xfrm state` (deux SA ESP) ; ping après tunnel (5 sur 5) ; capture : 4 messages IKE puis ESP | [`configs/lab1/`](../configs/lab1/), [`captures/lab1-GWHQ-INET.pcapng`](../captures/lab1-GWHQ-INET.pcapng), `docs/img/lab1/lab1-ping-avant.png`, `lab1-list-sas.png`, `lab1-xfrm-state.png`, `lab1-ping-apres.png`, `lab1-wireshark-ike.png`, `lab1-wireshark-esp.png` | Conforme à l'attendu |
| 2 | Tunnel GRE, OSPF dans le tunnel, puis IPsec en mode transport | `ping` dans le GRE ; `show ip ospf neighbor` (Full) ; capture A (GRE et OSPF lisibles) ; capture B (plus que de l'ESP, OSPF toujours Full) | [`configs/lab2/`](../configs/lab2/), [`captures/lab2-A-gre.pcapng`](../captures/lab2-A-gre.pcapng), [`captures/lab2-B-gre-ipsec.pcapng`](../captures/lab2-B-gre-ipsec.pcapng), `docs/img/lab2/` | Conforme à l'attendu |
| 3 | Interfaces, OSPF et LDP des six routeurs du cœur | `show ip ospf neighbor` (Full), `show mpls ldp neighbor`, `show mpls ldp ipv4 binding`, `ip -M route` ; captures sur L2 et L5 | [`configs/lab3/`](../configs/lab3/), [`captures/lab3-L2.pcapng`](../captures/lab3-L2.pcapng), [`captures/lab3-L5.pcapng`](../captures/lab3-L5.pcapng), `docs/img/lab3/` | **Écart** : le bloc LDP chargé avec `vtysh -f` a été en partie refusé (voir section 6) ; corrigé par des commandes `vtysh -c` |
| 4 | VRF Linux, iBGP VPNv4, instances BGP par VRF (RD, RT), CE | `show bgp ipv4 vpn summary` ; tables de routage des VRF ; pings croisés (réussis dans la VRF d'un client, échoués vers l'autre) ; captures sur L2 et L5 (deux labels, puis un) | [`configs/lab4/lab4-configs.md`](../configs/lab4/lab4-configs.md), [`captures/lab4-L2.pcapng`](../captures/lab4-L2.pcapng), [`captures/lab4-L5.pcapng`](../captures/lab4-L5.pcapng), `docs/img/lab4/` | Conforme après correction de trois problèmes (section 6) |
| 5 | VRF SERVICES, serveur configuré comme un CE, variantes 1 et 2 de l'extranet | Session PE2—SRV ; pings des deux variantes ; `show bgp vrf SERVICES ipv4 unicast 10.1.1.0/24` (conflit : deux chemins, un seul retenu) ; table de SERVICES en variante 2 ; captures sur L4 et L6 | [`configs/lab5/lab5-configs.md`](../configs/lab5/lab5-configs.md), [`captures/lab5-L4.pcapng`](../captures/lab5-L4.pcapng), [`captures/lab5-L6.pcapng`](../captures/lab5-L6.pcapng), `docs/img/lab5/lab5-summary-services.png`, `lab5-ping-CE-M1-SVR-conflit.png`, `lab5-vrf-services-ipv4-unicast.png`, `lab5-variante2-ping-CE-A2-SVR.png`, `lab5-variante2-ping-CE-M2-SVR.png` | Conforme ; le conflit est observé (CE-A1 : 3 réponses sur 3, CE-M1 : 0 sur 3) |
| 6 | Suppression de LDP, activation de SR dans OSPF (SRGB 16000 à 23999, index 1 à 13) ; expérience du SRGB différent sur P2 | `show ip ospf database segment-routing`, `show mpls table`, `ip -M route`, `show ip route 10.0.0.3` ; capture : `[16003 \| VPN]` sur L2, `[VPN]` sur L5 | [`configs/lab6/lab6-configs.md`](../configs/lab6/lab6-configs.md), [`captures/lab6-L2.pcapng`](../captures/lab6-L2.pcapng), [`captures/lab6-L5.pcapng`](../captures/lab6-L5.pcapng), `docs/img/lab6/lab6-ospf-database-sr.png`, `lab6-mpls-table.png`, `lab6-route-pe3.png`, `lab6-capture-L2.png`, `lab6-capture-L5.png` | SR conforme ; **écart** : l'expérience du SRGB n'a pas donné le label prédit (voir section 6) |
| 7 | Activation de `fast-reroute ti-lfa` ; protocole de mesure (ping toutes les 50 ms, coupure par `ip link set eth1 down`) ; prédiction de la pile de réparation | Commande acceptée ; `show ip route 10.0.0.3` (secours `b` avec `16013/16003`) ; journal du ping ; captures sur L1 et L2 | [`configs/lab7/config.md`](../configs/lab7/config.md), [`configs/lab7/avec-ti-lfa.txt`](../configs/lab7/avec-ti-lfa.txt), [`captures/lab7-L1.pcapng`](../captures/lab7-L1.pcapng), [`captures/lab7-L2.pcapng`](../captures/lab7-L2.pcapng), `docs/img/lab7/lab7-ti-lfa.png`, `lab7-ping-avec-tilfa.png`, `lab7-capture-L1.png`, `lab7-capture-L2.png` | Secours calculé confirmé ; **écart** : pile de réparation non vue sur le fil, apport de TI-LFA non démontré (voir section 6) |

## 6. Erreurs, hypothèses et prédictions de l'assistant démenties par le laboratoire

La vérification a démenti l'assistant à plusieurs reprises. Ces cas sont déclarés ici parce qu'ils montrent pourquoi chaque proposition a été testée avant d'être retenue.

| Labo | Ce que l'assistant avait proposé ou supposé | Ce que le laboratoire a montré | Suite donnée |
|---|---|---|---|
| 3 | Un bloc de configuration LDP à appliquer avec `vtysh -f` | Trois lignes refusées (`Unknown command`) : LDP sans interface, sorties `show mpls ldp` vides | Commandes `vtysh -c` séparées ; écart noté dans les comptes rendus |
| 3 | Un premier diagnostic : FRR ne tournerait pas sur PE1 | Faux : les captures d'écran de `ps` montraient les démons FRR en marche. La vraie cause était le bloc LDP incomplet, repérée par l'auteur dans les messages d'erreur | Diagnostic corrigé |
| 4 | L'assistant n'avait pas tenu compte du redémarrage des nœuds : P1, P2 et P3 n'étaient plus configurés | Sessions iBGP en `Active` et pings en échec | Cœur remis en état avant de continuer |
| 4 | Une hypothèse sur l'adresse de `eth3` côté PE3 | Non confirmée ; la cause réelle (RT d'export manquant) a été trouvée par l'auteur | Rétablissement du RT d'export |
| 4 | Un guide sans vérifier que FRR tournait sur les CE | « failed to connect to any daemons » : FRR arrêté sur ces nœuds | Démarrage de FRR, puis nouvelle application de la configuration |
| 5 | Pour un ping CE-A2 vers `10.1.3.1` réussi, deux hypothèses (erreur de RT, réexport par PE2) | Fausses : les sorties de PE3 montraient des RT corrects. La cause était l'adresse `10.1.3.1/24` ajoutée par erreur sur `lo` de CE-A2 | Adresse retirée ; leçon sur la vérification des tests |
| 6 | Prédiction : avec le SRGB `17000 - 24999` sur P2, le label passe à 17003 | Label resté à 16003 | Écart documenté, non expliqué |
| 7 | Prédiction : une pile de réparation à trois labels visible sur le fil, avec un gain mesurable | Aucune pile à trois labels vue ; mesures identiques avec et sans TI-LFA | Écart documenté ; explication en hypothèse |

## 7. Points à vérifier par l'auteur

- **Les renvois aux diapositives** (13, 21, 23, 26, 30, 38, 43, 50, 52, etc.) viennent du guide, pas des diapositives elles-mêmes.
- **Les explications marquées « hypothèse »** (notamment sur TI-LFA et le noyau Linux, et sur le choix du meilleur chemin dans le conflit de l'extranet) ne sont pas démontrées par une mesure.
- **Les champs entre chevrons** dans les documents (par exemple `<à préciser>`) sont à compléter.

## 8. Responsabilité

L'auteur a exécuté toutes les commandes, relevé tous les résultats, relu et compris les explications avant de les inclure dans le dépôt, et reste responsable du contenu rendu. Aucune donnée personnelle ni secret n'a été transmis à l'assistant : la clé partagée IPsec (`Cle-TP-Seance04`) est une clé de laboratoire, et les adresses utilisées sont des plages réservées à la documentation ou privées.
