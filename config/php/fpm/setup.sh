#!/bin/bash
# Chuyển Apache từ mod_php (php7_module + mpm_prefork) sang PHP-FPM (proxy_fcgi + mpm_event).
# Lý do: CVE-2026-150630 (use-after-free trong mod_php), PHP-FPM không bị ảnh hưởng.
# Yêu cầu: php-fpm đã được build cùng bản vá PHP2Shell (config/php/php2shell/apply.sh, PHP 7.4).
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"

[ -x /usr/local/sbin/php-fpm ] || { echo "PHP-FPM: không có /usr/local/sbin/php-fpm (chỉ hỗ trợ PHP 7.4 build qua apply.sh)" >&2; exit 1; }

# Gỡ hẳn mod_php: module cũ của base image không được build lại và vẫn chứa lỗi.
a2dismod -q php7 mpm_prefork >/dev/null 2>&1 || true
rm -f /etc/apache2/mods-available/php7.* /usr/lib/apache2/modules/libphp7.so
a2disconf -q docker-php >/dev/null 2>&1 || true
rm -f /etc/apache2/conf-available/docker-php.conf

a2enmod -q mpm_event proxy_fcgi setenvif >/dev/null
cp "$HERE/apache-php-fpm.conf" /etc/apache2/conf-available/lms-php-fpm.conf
a2enconf -q lms-php-fpm >/dev/null

rm -rf /usr/local/etc/php-fpm.d
cp "$HERE/php-fpm.conf" /usr/local/etc/php-fpm.conf
install -m 0755 "$HERE/lms-foreground" /usr/local/bin/lms-foreground
mkdir -p /run/php && chown www-data:www-data /run/php

php-fpm -t
apache2ctl -t
echo "PHP-FPM: Apache đã chuyển sang proxy_fcgi + mpm_event."
