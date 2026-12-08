#!/bin/bash

# Move any new IPKs from compilation directory:
cd $(dirname $0)
ls ~/Compile/ipks/*.ipk 2> /dev/null | grep -v argon | while read FILE; do
	NAME=$(basename $FILE | cut -d_ -f 1)
	rm ${NAME}_*.ipk 2> /dev/null
	mv ${FILE} ./
done
chmod -Rf -x *.ipk *.apk

#############################################################################################
# Repository creation code for IPK packages
#############################################################################################
# Define the variables needed:
SCRIPT="$HOME/Compile/openwrt-24.10.8-x86/scripts/ipkg-make-index.sh"
KEY="$HOME/Compile/openwrt/openWrtUsign.key"

function mkhash()
{
	pushd $1 > /dev/null
	MKHASH="$HOME/Compile/openwrt-24.10.8-x86/staging_dir/host/bin/mkhash" $SCRIPT . | tee Packages.manifest | sed "s|Filename: |Filename: $1/|g";
	mkpackage $1
	popd > /dev/null
}
function mkpackage()
{
	# Return if calculated sha256sum hash has changed: 	
	CUR=$(sha256sum *.ipk 2> /dev/null | sha256sum)
	OLD=$(cat .hash.txt 2> /dev/null)
	[[ "${CUR}" == "${OLD}" ]] && return
	echo "${CUR}" > .hash.txt

	grep -vE '^Require' Packages.manifest > Packages
	gzip -9nc Packages > Packages.gz
	usign -S -m Packages -s $KEY
}
#{ mkhash ipk/all; mkhash ipk/aarch64_cortex-a53; mkhash ipk/x86_64; } 2>/dev/null > Packages.manifest
#mkpackage .

#############################################################################################
# Repository creation code for APK packages
#############################################################################################
function apk_package()
{
    # Save current directory and jump into the target package directory
    pushd "$1" > /dev/null

	# Return if calculated sha256sum hash has changed: 	
	CUR=$(sha256sum *.apk 2> /dev/null | sha256sum)
	OLD=$(cat .hash.txt 2> /dev/null)
	if [[ "${CUR}" == "${OLD}" ]]; then
		popd > /dev/null
		return
	fi
	echo "${CUR}" > .hash.txt

    # Run the indexer using purely relative local targets (*.apk)
    $HOME/Compile/openwrt/router/staging_dir/host/bin/apk mkndx \
        --root "$HOME/Compile/openwrt/nas" \
        --keys-dir "$HOME/Compile/Builder-Router/keys/" \
        --sign "$HOME/Compile/Builder-Router/keys/local-private-key.pem" \
        --output packages.adb \
        --allow-untrusted \
        *.apk

    # Return to your original working directory
    popd > /dev/null
}

apk_package apk/all
apk_package apk/aarch64_cortex-a53
apk_package apk/aarch64_cortex-a72
apk_package apk/x86_64
