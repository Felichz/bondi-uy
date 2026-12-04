#!/usr/bin/env bash
# Builds OTP's graph for Montevideo into $WORK/graph.obj (docs/backend.md).
#
#   WORK      folder for inputs and output (default: ./work)
#   GTFS_ZIP  existing GTFS to use; without it, the official one is downloaded
#             from the Intendencia's API (needs MVD_CLIENT_ID / MVD_CLIENT_SECRET)
#   OSM_PBF   existing OSM extract of Uruguay; without it, Geofabrik's
#   OTP_JAR   existing OTP jar; without it, OTP_VERSION from Maven Central
#   XMX       heap for the build (default 3G)
#
# Needs: java 21, curl, osmium-tool.
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/work}"
OTP_VERSION="${OTP_VERSION:-2.7.0}"
XMX="${XMX:-3G}"
# The STM's stops span -56.40..-55.99 / -34.93..-34.72; ~5 km of margin so
# walks at the edges have streets.
BBOX="-56.46,-34.98,-55.93,-34.66"
mkdir -p "$WORK"

if [[ -n "${GTFS_ZIP:-}" ]]; then
  cp "$GTFS_ZIP" "$WORK/mvd.gtfs.zip"
else
  token=$(curl -sf -X POST \
    'https://mvdapi-auth.montevideo.gub.uy/auth/realms/pci/protocol/openid-connect/token' \
    --data-urlencode grant_type=client_credentials \
    --data-urlencode "client_id=$MVD_CLIENT_ID" \
    --data-urlencode "client_secret=$MVD_CLIENT_SECRET" |
    sed -E 's/.*"access_token":"([^"]+)".*/\1/')
  curl -sfL -H "Authorization: Bearer $token" -o "$WORK/mvd.gtfs.zip" \
    'https://api.montevideo.gub.uy/api/transportepublico/buses/gtfs/static/latest/google_transit.zip'
fi

if [[ -n "${OSM_PBF:-}" ]]; then
  cp "$OSM_PBF" "$WORK/uruguay.osm.pbf"
elif [[ ! -f "$WORK/uruguay.osm.pbf" ]]; then
  curl -sfL -o "$WORK/uruguay.osm.pbf" \
    'https://download.geofabrik.de/south-america/uruguay-latest.osm.pbf'
fi
# Only the metropolitan area: a smaller graph loads faster and needs less memory.
osmium extract --overwrite -b "$BBOX" -s smart \
  -o "$WORK/montevideo.osm.pbf" "$WORK/uruguay.osm.pbf"
rm -f "$WORK/uruguay.osm.pbf"

if [[ -n "${OTP_JAR:-}" ]]; then
  cp "$OTP_JAR" "$WORK/otp.jar"
elif [[ ! -f "$WORK/otp.jar" ]]; then
  curl -sfL -o "$WORK/otp.jar" \
    "https://repo1.maven.org/maven2/org/opentripplanner/otp/$OTP_VERSION/otp-$OTP_VERSION-shaded.jar"
fi

cp "$HERE/build-config.json" "$HERE/router-config.json" "$HERE/otp-config.json" "$WORK/"
java -Xmx"$XMX" -jar "$WORK/otp.jar" --build --save "$WORK"
ls -la "$WORK/graph.obj"
