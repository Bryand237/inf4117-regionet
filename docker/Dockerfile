FROM frrouting/frr:latest
RUN apk add --no-cache strongswan iproute2 iputils tcpdump bash \
 && sed -i -E 's/^(bgpd|ospfd|ldpd|nhrpd)=no/\1=yes/' /etc/frr/daemons
COPY mpls-init.sh /usr/local/bin/mpls-init.sh
RUN chmod +x /usr/local/bin/mpls-init.sh