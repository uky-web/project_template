#!/bin/bash
set -e

PROJECT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )/.." &> /dev/null && pwd )
DB_DIR="${PROJECT_DIR}/reference"
DB_NAME="sanitized.sql.gz"
CONFIG_DIR="${PROJECT_DIR}/config/sync"

# Import the reference DB
if [ -f "${DB_DIR}/${DB_NAME}" ]; then

    # Generate settings.php before importing the database.
    if [ ! -f "web/sites/default/settings.php" ]; then
        echo "Generating settings.php file..."
        cp web/sites/default/default.settings.php web/sites/default/settings.php
    fi

    echo "Reference database found. Importing..."
    ddev import-db --file="${DB_DIR}/${DB_NAME}"
    ddev drush updb -y
    mv config/sync/stage_file_proxy.settings.yml config/
    ddev drush cr
    ddev drush cim -y
    ddev drush cr
    ddev drush en stage_file_proxy
    ddev drush cex -y
    mv config/stage_file_proxy.settings.yml config/sync/
    cp "${PROJECT_DIR}/.ddev/ldap_servers.server.ukad.yml" "${CONFIG_DIR}"
    ddev drush cr
    ddev drush cim -y

    file="reference/.siteurl"

    if [ -s "$file" ]; then
        siteurl=$(cat "$file")
        ddev drush config-set stage_file_proxy.settings origin "$siteurl" -y
        ddev drush config-set stage_file_proxy.settings hotlink true -y
        ddev drush cr
        echo "Stage File Proxy enabled and configured..."
    else
        echo ".siteurl file is empty. Skipping configuration..."
    fi

    # Discard changes to core.extension.yml so stage_file_proxy
    # being enabled doesn't get committed.
    git checkout config/sync/core.extension.yml

    ddev drush cr
    ddev drush user:create admin --password="admin"
    ddev drush urol "administrator" admin
    ddev drush php-eval 'node_access_rebuild();'
else
    echo "No reference database found. Running site-install..."
    ddev drush si -y --account-pass=admin --site-name='uky_base' uky_base
    ddev drush php-eval 'node_access_rebuild();'
    ddev drush cex -y
fi