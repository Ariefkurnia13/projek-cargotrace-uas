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

# Set up environment file
RUN cp .env.example .env

# Install dependencies & optimize
RUN composer install --no-dev --optimize-autoloader --no-interaction

# Generate app key & run migrations with seeders
RUN php artisan key:generate --force && \
    touch database/database.sqlite && \
    php artisan migrate:fresh --seed --force && \
    php artisan config:cache && \
    php artisan route:cache && \
    php artisan view:cache

# Set permissions
RUN chown -R www-data:www-data /var/www/storage /var/www/bootstrap/cache /var/www/database

# Expose Render port
ENV PORT=10000
EXPOSE 10000

# Start command
CMD php artisan serve --host=0.0.0.0 --port=$PORT