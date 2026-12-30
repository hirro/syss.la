#!/bin/sh
# Checks the example files against the schema.
# Needs: pipx install check-jsonschema
set -e
cd "$(dirname "$0")"
for part in customers projects timeEntries; do
  directory=$(echo "$part" | tr '[:upper:]' '[:lower:]')
  # Validate against the exact definition, so a customer never passes as a project.
  schema=$(mktemp)
  sed "s|\"anyOf\": \[|\"\$ref\": \"#/\$defs/$part\", \"x-parts\": [|" storage.schema.json > "$schema"
  check-jsonschema --schemafile "$schema" examples/"$directory"/*.json
done
