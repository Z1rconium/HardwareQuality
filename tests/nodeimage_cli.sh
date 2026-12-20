#!/bin/bash
# Load definitions only. Never run benchmarks or send a real upload.
set -e
cd "$(dirname "$0")/.."
source <(sed '/^adaptoslocale$/,$d' hardware.sh)
NODEIMAGE_API_KEY=env-test
get_opts -F || :
[[ $ERRORcode == 0 && $NODEIMAGE_API_KEY == env-test ]]
get_opts -k cli-test -E || :
[[ $ERRORcode == 0 && $NODEIMAGE_API_KEY == cli-test && $YY == en ]]
get_opts --nodeimage-api-key long-test -F || :
[[ $ERRORcode == 0 && $NODEIMAGE_API_KEY == long-test && $mode_fast == 1 ]]

for lang in cn en; do
    YY=$lang
    set_language || :
    header=$(show_head)
    [[ $header == *'bash <(curl -Ls https://hw.z1rconium.org)'* ]]
    [[ $header != *long-test* && $shelp != *long-test* ]]
done

curl(){
    local header
    read -r header
    [[ $header == 'header = "X-API-Key: long-test"' && $* == *'-K -'* && $* != *long-test* ]] || return 1
    local spec="${!#}"
    spec="${spec#image=@}"
    local png_path="${spec%%;*}"
    [[ -s $png_path && $spec == *";type=image/png;filename=report.png" ]] || return 1
    local default_out=$'{"links":{"direct":"https://example.org/direct.png"}}\n200'
    printf '%s\n' "${MOCK_CURL_OUT:-$default_out}"
}
[[ $(upload_report_image "$header") == https://example.org/direct.png ]]
MOCK_CURL_OUT=$'{"data":{"url":"https://example.org/test.png"}}\n200'
[[ $(upload_report_image "$header") == https://example.org/test.png ]]

err_file=$(mktemp)
trap 'rm -f "$err_file"' EXIT
MOCK_CURL_OUT=$'<!DOCTYPE html><title>Just a moment...</title><script>window._cf_chl_opt={};</script>\n403'
out=$(upload_report_image "$header" 2>"$err_file") && exit 1 || :
[[ -z $out ]]
err=$(<"$err_file")
[[ $err == *Cloudflare* && $err != *'invalid API key'* ]]

MOCK_CURL_OUT=$'{"success":false,"message":"Invalid API key","docs":"https://nodeimage.com/docs"}\n401'
out=$(upload_report_image "$header" 2>"$err_file") && exit 1 || :
[[ -z $out ]]
err=$(<"$err_file")
[[ $err == *'[HTTP 401]: Invalid API key'* ]]

for value in '' -F $'bad\nheader'; do
    ERRORcode=0
    get_opts -k "$value" || :
    [[ $ERRORcode == 1 && $NODEIMAGE_API_KEY == long-test ]]
done
ERRORcode=0
get_opts --nodeimage-api-key || :
[[ $ERRORcode == 1 ]]

[[ $shelp == *'/path/to/file.png'* ]]
tmp_dir=$(mktemp -d)
trap 'rm -rf "$err_file" "$tmp_dir"' EXIT
ERRORcode=0; mode_output=0; outputfile=""
get_opts -o "$tmp_dir/local.png" || :
[[ $ERRORcode == 0 && $mode_output == 1 && $outputfile == "$tmp_dir/local.png" && -e $outputfile ]]
save_report_png "$header" "$outputfile"
python3 -c "from PIL import Image; im = Image.open('$tmp_dir/local.png'); assert im.size[0] > 100 and im.size[1] > 20"

ERRORcode=0; mode_output=0; outputfile=""
get_opts -o "$tmp_dir/local.png" || :
[[ $ERRORcode == 10 ]]

save_report_png "" "$tmp_dir/empty.png" 2>/dev/null || rm -f "$tmp_dir/empty.png"
[[ ! -e "$tmp_dir/empty.png" ]]
