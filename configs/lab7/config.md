# Configurations pour le labo 7

**Base** : Configuration du labo 6

Sur **PE1**
```bash
vtysh <<'EOF'
configure terminal
router ospf
 fast-reroute ti-lfa
exit
end
EOF
```

Sur les autres routers du coeurs
```bash
vtysh <<'EOF'
configure terminal
router ospf
 fast-reroute ti-lfa
exit
end
write memory
EOF
```

Sur **PE1** pour simuler sans TI-LFA
```bash
vtysh <<'EOF'
configure terminal
router ospf
 no fast-reroute ti-lfa
exit
end
EOF
```
