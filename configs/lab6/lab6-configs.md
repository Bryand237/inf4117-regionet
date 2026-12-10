# Laboratoire 6 : configurations de SR-MPLS (remplacement de LDP)

Chaque bloc est à coller **en entier** dans la console du routeur indiqué, sur les **six routeurs du cœur** (PE1, PE2, PE3, P1, P2, P3). Les CE et SRV ne sont pas concernés.

**Avant de commencer**

1. Le VPN fonctionne encore avec LDP : un ping de CE-A1 vers CE-A2 réussit.
2. FRR tourne sur chacun des six routeurs : `vtysh -c 'show version'` répond sans « failed to connect to any daemons ».
3. Les piles de labels observées avec LDP au laboratoire 4 (liens L2 et L5) sont notées : elles servent au tableau de comparaison du compte rendu.

**SR-MPLS est expérimental dans FRR**, et la version installée (8.4) est plus ancienne que la documentation citée par le guide. Si une ligne est refusée (`% Unknown command`), ne pas continuer : noter la ligne et le message.

**Ce que fait chaque bloc**

1. `no mpls ldp` supprime LDP (le cœur n'a plus que OSPF pour les labels) ;
2. la section `router ospf` active les LSA opaques et le routage par segment ;
3. `segment-routing global-block 16000 23999` définit le SRGB (le même sur tous les routeurs) ;
4. `segment-routing prefix <loopback>/32 index <n>` annonce le Prefix-SID : le label d'un routeur est **16000 + son index**.

| Routeur | Loopback | Index | Label attendu |
|---|---|---|---|
| PE1 | 10.0.0.1/32 | 1 | 16001 |
| PE2 | 10.0.0.2/32 | 2 | 16002 |
| PE3 | 10.0.0.3/32 | 3 | 16003 |
| P1 | 10.0.0.11/32 | 11 | 16011 |
| P2 | 10.0.0.12/32 | 12 | 16012 |
| P3 | 10.0.0.13/32 | 13 | 16013 |

**Retour en arrière.** Si SR-MPLS ne fonctionne pas, le guide prévoit de noter l'échec dans le compte rendu et de revenir à LDP : sur chaque routeur, rétablir LDP avec la commande de la section « Correctif rapide » de `lab3-configs.md`, puis vérifier avec `show mpls ldp neighbor`.

## PE1

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.1
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.1
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.1/32 index 1
exit
end
write memory
EOF
```

## PE2

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.2
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.2
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.2/32 index 2
exit
end
write memory
EOF
```

## PE3

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.3
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.3
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.3/32 index 3
exit
end
write memory
EOF
```

## P1

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.11
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.11
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.11/32 index 11
exit
end
write memory
EOF
```

## P2

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.12
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.12
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.12/32 index 12
exit
end
write memory
EOF
```

## P3

```bash
vtysh <<'EOF'
configure terminal
no mpls ldp
router ospf
 ospf router-id 10.0.0.13
 capability opaque
 mpls-te on
 mpls-te router-address 10.0.0.13
 router-info area 0.0.0.0
 segment-routing on
 segment-routing global-block 16000 23999
 segment-routing node-msd 8
 segment-routing prefix 10.0.0.13/32 index 13
exit
end
write memory
EOF
```

## Si la base SR ne liste que le routeur local

Les LSA opaques ne sont échangés que si les deux voisins se sont annoncés comme capables de les traiter. Après avoir collé le bloc sur **tous** les routeurs et attendu une minute, si `show ip ospf database segment-routing` ne liste qu'un seul routeur, relancer les voisinages OSPF sur chaque routeur :

```bash
vtysh -c 'clear ip ospf neighbor'
```

Attendre 30 à 40 secondes (les voisins repassent en `Full`), puis refaire la vérification.

## Vérifications

Sur chaque routeur (au moins PE1, P2 et PE3) :

```bash
vtysh -c 'show ip ospf neighbor'
vtysh -c 'show ip ospf database segment-routing'
vtysh -c 'show mpls table'
ip -M route
```

Sur **PE1** :

```bash
vtysh -c 'show ip route 10.0.0.3'
```

Résultat attendu :

- les voisins OSPF sont **Full** ;
- la base SR liste les **six routeurs** avec leur SRGB `16000 - 23999` et leur index ;
- la table des labels (`ip -M route`, `show mpls table`) contient les labels **16001 à 16013** ;
- `show ip route 10.0.0.3` sur PE1 montre un chemin par P2 avec le **label 16003** ;
- le ping de CE-A1 vers CE-A2 refonctionne.

Si le ping échoue, vérifier que le prochain saut BGP `10.0.0.3` est joignable avec ce label (`show ip route 10.0.0.3` sur PE1), puis `show bgp ipv4 vpn summary` (sessions **Established**).

## Capture Wireshark

Capture du lien **L2** (PE1 — P2) puis de **L5** (P2 — PE3), pendant `ping -c 5 -I 10.1.1.1 10.1.2.1` depuis CE-A1.

| Lien | Filtre | Attendu |
|---|---|---|
| L2 | `mpls` | deux labels : **16003** (SRGB + index de PE3) au-dessus, le label VPN en dessous |
| L5 | `mpls` | un seul label : le label VPN (P2 retire le label de transport, PHP) |
| L2 puis L5 | `mpls.label == 16003` | 16003 sur L2, absent de L5 |

## Expérience facultative : un SRGB différent sur P2

Donner à P2 un SRGB différent en gardant ses index, et observer comment le label entre PE1 et P2 change. Sur **P2** :

```bash
vtysh <<'EOF'
configure terminal
router ospf
 segment-routing global-block 17000 24999
exit
end
EOF
```

Attendre une trentaine de secondes, relancer le ping de CE-A1 vers CE-A2 avec la capture sur L2, puis noter le label du dessus. **Rétablir ensuite** :

```bash
vtysh <<'EOF'
configure terminal
router ospf
 segment-routing global-block 16000 23999
exit
end
write memory
EOF
```
