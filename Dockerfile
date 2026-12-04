# bookworm because trixie dropped libc-client which php imap needs
FROM php:8.3-apache-bookworm

ARG ZPUSH_VERSION=2.8.0
LABEL org.opencontainers.image.title="z-push-dockerized" \
      org.opencontainers.image.description="Z-Push ActiveSync with the IMAP backend"

RUN apt-get update \
 && apt-get install -y --no-install-recommends libc-client-dev libkrb5-dev libicu-dev mime-support ca-certificates patch \
 && docker-php-ext-configure imap --with-kerberos --with-imap-ssl \
 && docker-php-ext-install -j"$(nproc)" imap intl sysvsem sysvshm pcntl \
 && apt-get purge -y --auto-remove libc-client-dev libkrb5-dev libicu-dev \
 && apt-get install -y --no-install-recommends libc-client2007e libkrb5-3 libicu72 \
 && rm -rf /var/lib/apt/lists/*

COPY patches /tmp/patches
RUN mkdir -p /usr/share/z-push /var/lib/z-push /var/log/z-push \
 && curl -fsSL -o /tmp/zpush.tgz "https://github.com/Z-Hub/Z-Push/archive/refs/tags/${ZPUSH_VERSION}.tar.gz" \
 && tar xzf /tmp/zpush.tgz -C /tmp \
 && cp -a /tmp/Z-Push-${ZPUSH_VERSION}/src/. /usr/share/z-push/ \
 && for p in /tmp/patches/*.patch; do patch -d /usr/share/z-push -p1 < "$p"; done \
 && cp /usr/share/z-push/config.php /usr/share/z-push/config.php.dist \
 && cp /usr/share/z-push/backend/imap/config.php /usr/share/z-push/backend/imap/config.php.dist \
 && rm -rf /tmp/zpush.tgz /tmp/Z-Push-* /tmp/patches \
 && chown -R www-data:www-data /var/lib/z-push /var/log/z-push

COPY z-push.conf /etc/apache2/conf-available/z-push.conf
COPY php-zpush.ini /usr/local/etc/php/conf.d/zz-zpush.ini
COPY entrypoint.sh /usr/local/bin/zpush-entrypoint
RUN chmod +x /usr/local/bin/zpush-entrypoint \
 && a2enconf z-push && a2enmod headers remoteip \
 && echo "ServerName localhost" > /etc/apache2/conf-available/servername.conf && a2enconf servername

VOLUME ["/var/lib/z-push", "/var/log/z-push"]
EXPOSE 80
HEALTHCHECK --interval=60s --timeout=10s CMD curl -fsS -o /dev/null http://localhost/healthz || exit 1
ENTRYPOINT ["zpush-entrypoint"]
CMD ["apache2-foreground"]
