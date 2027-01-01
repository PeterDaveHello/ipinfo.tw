FROM alpine:3.24 as prepare

ARG MAXMIND_LICENSE_KEY

RUN mkdir /GeoLite2/
WORKDIR /GeoLite2/

ENV MAXMIND_BASE_URL "https://download.maxmind.com/app/geoip_download?license_key=$MAXMIND_LICENSE_KEY&"

RUN wget "${MAXMIND_BASE_URL}edition_id=GeoLite2-ASN&suffix=tar.gz" -O GeoLite2-ASN.tar.gz
RUN wget "${MAXMIND_BASE_URL}edition_id=GeoLite2-ASN&suffix=tar.gz.sha256" -O GeoLite2-ASN.tar.gz.sha256
RUN sed 's/GeoLite2-ASN_[0-9]*.tar.gz/GeoLite2-ASN.tar.gz/g' -i GeoLite2-ASN.tar.gz.sha256
RUN sha256sum -c GeoLite2-ASN.tar.gz.sha256
RUN tar xvf GeoLite2-ASN.tar.gz --strip 1

RUN wget "${MAXMIND_BASE_URL}edition_id=GeoLite2-Country&suffix=tar.gz" -O GeoLite2-Country.tar.gz
RUN wget "${MAXMIND_BASE_URL}edition_id=GeoLite2-Country&suffix=tar.gz.sha256" -O GeoLite2-Country.tar.gz.sha256
RUN sed 's/GeoLite2-Country_[0-9]*.tar.gz/GeoLite2-Country.tar.gz/g' -i GeoLite2-Country.tar.gz.sha256
RUN sha256sum -c GeoLite2-Country.tar.gz.sha256
RUN tar xvf GeoLite2-Country.tar.gz --strip 1

FROM alpine:3.24 as release
LABEL name="ipinfo.tw"
RUN mkdir -p /run/nginx/ /usr/share/GeoIP/
COPY --from=prepare /GeoLite2/*.mmdb /usr/share/GeoIP/

# hadolint ignore=DL3018
RUN apk add --no-cache nginx nginx-mod-http-geoip2 \
 && rm -f /etc/nginx/conf.d/default.conf

COPY nginx/nginx.conf         /etc/nginx/
COPY nginx/conf.d/*           /etc/nginx/conf.d/

# GoogleContainerTools/kaniko#1278 workaround
RUN test -e /var/run || ln -s /run /var/run

# Use the account created by the Alpine nginx package.
# hadolint ignore=DL3066
USER nginx

RUN nginx -t 1>&2

# The shell maps every wget failure to Docker health status 1.
# hadolint ignore=DL3025
HEALTHCHECK --timeout=10s --start-period=5s CMD wget -O /dev/null http://127.0.0.1:8080 || exit 1

EXPOSE 8080

ENTRYPOINT [ "/usr/sbin/nginx", "-g", "daemon off;" ]
