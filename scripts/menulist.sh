#!/bin/bash

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
REPO_ROOT=$(dirname -- "${SCRIPT_DIR}")
OUTPUT_FILE="${REPO_ROOT}/menuselections.conf"

DEFAULT_OSGEOLIVE_DIR="${HOME}/osgeolive/OSGeoLive"

usage() {
  echo "Usage: bash scripts/menulist.sh [OSGEOLIVE_DIR]"
  echo
  echo "Generate menuselections.conf from an OSGeoLive checkout."
  echo "OSGEOLIVE_DIR defaults to ${DEFAULT_OSGEOLIVE_DIR}."
  echo "The output is written to ${OUTPUT_FILE}."
}

if [ "${1:-}" = "-h" ] || [ "${1:-}" = "--help" ]; then
  usage
  exit 0
fi

OSGEOLIVE_DIR="${1:-${DEFAULT_OSGEOLIVE_DIR}}"
if ! pushd "${OSGEOLIVE_DIR}" > /dev/null 2>&1; then
  echo "Error: OSGeoLive checkout not found: ${OSGEOLIVE_DIR}" >&2
  usage >&2
  exit 1
fi
OSGEOLIVE_DIR=$(pwd -P)

if [ ! -f bin/install_icons_and_menus.sh ]; then
  echo "Error: ${OSGEOLIVE_DIR} does not look like an OSGeoLive checkout" >&2
  echo "Expected: ${OSGEOLIVE_DIR}/bin/install_icons_and_menus.sh" >&2
  usage >&2
  exit 1
fi

MENUITEMS_FILE=$(mktemp "${TMPDIR:-/tmp}/osgeolive-menuitems.XXXXXX")
MENUSELECTIONS_TMP=$(mktemp "${OUTPUT_FILE}.XXXXXX")
trap 'rm -f -- "${MENUITEMS_FILE}" "${MENUSELECTIONS_TMP}"' EXIT

{
perl -ne 'print if /^DESKTOP_APPS=/ ... /###/' bin/install_icons_and_menus.sh | grep -v '#' > "${MENUITEMS_FILE}"
source "${MENUITEMS_FILE}"

function get_name {
  VALUE="$(git grep -A 10  '^\[Desktop Entry' $1  | grep '\-Name' | awk -F"-Name=" '{print $2}')"
}

get_name desktop-conf/menus/osgeo-main.directory
MAIN="$VALUE"
#echo "$MAIN"

get_name desktop-conf/menus/osgeo-desktopgis.directory
SECOND="$VALUE"
#echo "$SECOND"

for APP in $DESKTOP_APPS ; do
  FILE="$APP"
  case "$APP" in
    grass*) FILE="grass";;
    uDig) FILE="udig";;
    *) ;;
  esac

  get_name "bin/install_$FILE.sh"
  THIRD="$VALUE"

  case "$APP" in
    grass*) THIRD="GRASS GIS 8";;
    uDig) THIRD="uDig";;
    qgis) THIRD="QGIS Desktop";;
    saga) THIRD="SAGA GIS";;
    *) ;;
  esac

  APPL=".. |menu_${APP//\*}| replace:: :menuselection:\`$MAIN --> $SECOND --> $THIRD\`"
  echo "$APPL"
  #echo "$APP -> $APPL"
done



get_name desktop-conf/menus/osgeo-navigation.directory
SECOND="$VALUE"
#echo "$SECOND"
for APP in $NAV_APPS ; do
  FILE="$APP"
  case "$APP" in
    josm) FILE="osm";;
    osm_online) FILE="osm";;
    *) ;;
  esac

  get_name "bin/install_$FILE.sh"
  THIRD="$VALUE"

	case "$APP" in
		josm) THIRD="OpenStreetMap --> JOSM";;
		gpsprune) THIRD="GpsPrune";;
		xygrib) THIRD="XyGrib GRIB file viewer";;
		osm_online) THIRD="OpenStreetMap --> $THIRD";;
		*) ;;
	esac
  APPL=".. |menu_${APP//\*}| replace:: :menuselection:\`$MAIN --> $SECOND --> $THIRD\`"
	echo "$APPL"
	#echo "[$APP] -> [$APPL]"
done


get_name desktop-conf/menus/osgeo-geoservers.directory
SECOND="$VALUE"
#echo "$SECOND"
for APP in $WEB_SERVICES ; do
  #echo "working with: $APP"
  MENU="$APP"

  case "$APP" in
    qgis-server) FILE="qgis_server";;
    zoo-project) FILE="$APP";;
    *) FILE="${APP//[\*-]}";;
  esac

  if [[ "$FILE" = "geonetwork" ]] ; then
    get_name "app-conf/geonetwork/*.desktop" ;
  else
    get_name "bin/install_$FILE*.sh"
  fi
  THIRD="$VALUE"

  IFS='
'
  for t in $THIRD ; do
    case "${FILE}" in
      mapproxy) MENU="$FILE-${t%% *}"
        t="MapProxy --> $t" ;;
      geoserver) MENU="$FILE-${t%% *}"
        t="GeoServer --> $t" ;;
      etf) MENU="$FILEi-${t%% *}"
        t="ETF --> $t" ;;
      geonetwork) MENU="$FILE-${t%% *}"
        t="GeoNetwork --> $t" ;;
      52n)
        MENU="$FILE${t:(-3)}-${t%% *}"
        t="52North --> $t" ;;

      deegree | re3gistry | ncWMS | pygeoapi | actinia)
        MENU="$FILE-${t%% *}"
        t="$FILE --> $t" ;;
      *) ;;
    esac
    APPL=".. |menu_${MENU//\*}| replace:: :menuselection:\`$MAIN --> $SECOND --> $t\`"
    echo "$APPL"
  done
done


get_name desktop-conf/menus/osgeo-geoclients.directory
SECOND="$VALUE"
IFS=$' \t\n'
for APP in $BROWSER_CLIENTS ; do
  MENU="$APP"

  FILE="${APP//[\*-3]}"
  FILE="${FILE,,}"


  get_name "bin/install_$FILE*.sh"
  THIRD="$VALUE"

  IFS='
'
  for t in $THIRD ; do
    case "$FILE" in
      geonode)
        MENU="$FILE-${t%% *}"
        t="GeoNode --> $t";;
      *) ;;
    esac
    APPL=".. |menu_$MENU| replace:: :menuselection:\`$MAIN --> $SECOND --> $t\`"
    echo "$APPL"
  done
done
IFS=$' \t\n'


get_name desktop-conf/menus/osgeo-spatialtools.directory
SECOND="$VALUE"
for APP in $SPATIAL_TOOLS ; do
  MENU="$APP"

  case "$APP" in
    r) FILE="R";;
    jupyter*) FILE="jupyter";;
    mapslicer*) continue;;
    mapnik*) continue;;
    jupyter*) FILE="jupyter";;
    *) FILE="${APP//[\*-]}";;
  esac

  get_name "bin/install_$FILE*.sh"
  THIRD="$VALUE"

  case "$FILE" in
    monteverdi) THIRD="Monteverdi";;
    jupyter) THIRD="Jupyter Notebook";;
    *) ;;
  esac

  IFS='
'
  for t in $THIRD ; do
    APPL=".. |menu_$t| replace:: :menuselection:\`$MAIN --> $SECOND --> $t\`"
    echo "$APPL"
  done
done
IFS=$' \t\n'

get_name desktop-conf/menus/osgeo-geodatabase.directory
SECOND="$VALUE"
for APP in $DB_APPS ; do
  MENU="$APP"
  case "$APP" in
    *asdaman*) FILE="rasdaman";;
    shp2pgsql-gui | pgadmin4) continue;;
    spatialite-gui) FILE="spatialite";;
    *) FILE="${APP//[\*-]}";;
  esac

  if [[ "$FILE" = "phppgadmin" ]] ; then
    get_name "bin/service_postgresql.sh"
  else
    get_name "bin/install_$FILE.sh"
  fi
  THIRD="$VALUE"
  if [[ "$FILE" = "spatialite" ]]; then THIRD="Spatialite GUI"; fi

  IFS='
'
  for t in $THIRD ; do
    case "${FILE}" in
      rasdaman) MENU="$FILE-${t%% *}"
        t="Rasdaman --> $t" ;;
      *) ;;
    esac
    APPL=".. |menu_$MENU| replace:: :menuselection:\`$MAIN --> $SECOND --> $t\`"
    echo "$APPL"
  done
done
IFS=$' \t\n'
} > "${MENUSELECTIONS_TMP}"


popd > /dev/null || exit 1
if [ -e "${OUTPUT_FILE}" ]; then
  chmod --reference="${OUTPUT_FILE}" "${MENUSELECTIONS_TMP}" 2>/dev/null || chmod 644 "${MENUSELECTIONS_TMP}"
else
  chmod 644 "${MENUSELECTIONS_TMP}"
fi
mv -- "${MENUSELECTIONS_TMP}" "${OUTPUT_FILE}"
echo "Wrote ${OUTPUT_FILE}"
