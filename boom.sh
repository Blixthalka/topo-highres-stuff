#!/bin/sh


find $1 -maxdepth 1 -type f -print0 | while IFS= read -r -d '' file; do
    
    echo "Processing.. $file"

    filename=$(basename "$file")
    filename_base=$(echo $filename| cut -d'.' -f 1)

    cp $file /tmp/$filename 

    ./smooth.sh /tmp/$filename 
    mv Smooth.tif /tmp/Smooth.tif

    for elev in 2 3 5 10 20; do
        gdal_contour -a elev /tmp/Smooth.tif /tmp/contours.geojson -i $elev
        ogr2ogr -simplify 1 /tmp/simplified.geojson /tmp/contours.geojson

        ogr2ogr -f GeoJSON /tmp/filtered.geojson /tmp/simplified.geojson \
        -dialect sqlite \
        -sql "SELECT * FROM contour WHERE ST_Length(geometry) > 150"

        geoproject  'd3.geoIdentity().fitSize([1000, 1000], d)' < /tmp/filtered.geojson > /tmp/projected.geojson

        jq ".features[].properties |= (. + {strokeWidth: (if ((.elev|tonumber) % (${elev} * 5) == 0) then 1 else 0.5 end)})" /tmp/projected.geojson > /tmp/projected_with_flag.geojson

        # split into newline-delimited features for geo2svg
        jq -c '.features[]' /tmp/projected_with_flag.geojson > /tmp/projected_nd.geojson
        
        elev_padded=$(printf '%02d' "$elev")
        geo2svg --newline-delimited -w 1000 -h 1000 --stroke black < /tmp/projected_nd.geojson > ${filename_base}_${elev_padded}.svg

        rm /tmp/contours.geojson 
        rm /tmp/simplified.geojson 
        rm /tmp/projected.geojson
        rm /tmp/projected_nd.geojson
        rm /tmp/filtered.geojson
        rm /tmp/projected_with_flag.geojson
    done
    
    rm /tmp/Smooth.tif
done






