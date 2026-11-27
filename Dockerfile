FROM php:8.4-cli-alpine

# Install system dependencies & SQLite
RUN apk add --no-cache \
    git \
    curl \
    libpng-dev \
    libxml2-dev \
    zip \
    unzip \
    sqlite \
    sqlite-dev

# Install PHP extensions
RUN docker-php-ext-install pdo pdo_sqlite bcmath

# Install Composer
COPY --from=composer:latest /usr/bin/composer /usr/bin/composer

# Set working directory
WORKDIR /var/www

# Copy application files
COPY . .

# Create all required storage directories
RUN mkdir -p storage/framework/sessions \
    storage/framework/views \
    storage/framework/cache/data \
    storage/logs \
    bootstrap/cache \
    database

# Create production .env for SQLite
RUN echo "APP_NAME=CargoTrace" > .env && \
    echo "APP_ENV=production" >> .env && \
    echo "APP_KEY=" >> .env && \
    echo "APP_DEBUG=true" >> .env && \
    echo "APP_TIMEZONE=UTC" >> .env && \
    echo "APP_URL=https://projek-cargotrace-uas-production.up.railway.app" >> .env && \
    echo "APP_LOCALE=en" >> .env && \
    echo "APP_MAINTENANCE_DRIVER=file" >> .env && \
    echo "BCRYPT_ROUNDS=12" >> .env && \
    echo "DB_CONNECTION=sqlite" >> .env && \
    echo "DB_DATABASE=/var/www/database/database.sqlite" >> .env && \
    echo "SESSION_DRIVER=file" >> .env && \
    echo "SESSION_LIFETIME=120" >> .env && \
    echo "CACHE_STORE=file" >> .env && \
    echo "QUEUE_CONNECTION=sync" >> .env && \
    echo "FILESYSTEM_DISK=local" >> .env && \
    echo "LOG_CHANNEL=stack" >> .env && \
    echo "LOG_STACK=single" >> .env && \
    echo "MAIL_MAILER=log" >> .env && \
    echo 'CARGOTRACE_SCENARIO_GROUP="Group A"' >> .env && \
    echo "CARGOTRACE_DELAY_THRESHOLD_HOURS=12" >> .env && \
    echo "WEATHER_API_ENABLED=true" >> .env && \
    echo "WEATHER_API_TIMEOUT=3" >> .env && \
    echo "WEATHER_API_BASE_URL=https://api.open-meteo.com/v1/forecast" >> .env && \
    echo "GEOCODING_API_ENABLED=true" >> .env && \
    echo "GEOCODING_API_TIMEOUT=3" >> .env && \
    echo "GEOCODING_API_BASE_URL=https://nominatim.openstreetmap.org/search" >> .env

# Install dependencies
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Generate app key, create SQLite database, run migrations & seed
RUN php artisan key:generate --force && \
    touch database/database.sqlite && \
    php artisan migrate:fresh --seed --force

# Set permissions (make everything writable)
RUN chmod -R 777 storage bootstrap/cache database

# Railway uses PORT env variable (default 8080)
ENV PORT=8080
EXPOSE 8080

# Start command
CMD php artisan serve --host=0.0.0.0 --port=$PORT
