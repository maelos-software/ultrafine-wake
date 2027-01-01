#!/bin/bash
# Point the Homebrew cask to a published release, the latest one unless a tag is given. release.sh runs
# this. It can be repeated. Run it from the repository, whose git identity it commits with.
set -euo pipefail

repo="maelos-software/ultrafine-wake"
latest="$(gh release view --repo "$repo" --json tagName --jq .tagName)"
tag="${1:-$latest}"
if [[ ! $tag =~ ^v[0-9]+(\.[0-9]+)+$ ]]; then
    echo "error: $tag is not a release tag" >&2
    exit 1
fi
if [[ $tag != "$latest" ]]; then
    echo "error: the latest release is $latest; the cask doesn't go back to $tag" >&2
    exit 1
fi
version="${tag#v}"
digest="$(gh release view "$tag" --repo "$repo" --json isDraft,isImmutable,assets \
    --jq "select(.isImmutable and (.isDraft | not)) | .assets[] |
        select(.name == \"UltraFine-Wake-$version.zip\") | .digest")"
sum="${digest#sha256:}"
if [[ ! $sum =~ ^[0-9a-f]{64}$ ]]; then
    echo "error: $tag is not published and locked, or its zip is missing" >&2
    exit 1
fi

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git clone --quiet https://github.com/maelos-software/homebrew-tap.git "$work"
cask="$work/Casks/ultrafine-wake.rb"
sed -i '' -e "s/^  version \".*\"$/  version \"$version\"/" -e "s/^  sha256 \".*\"$/  sha256 \"$sum\"/" "$cask"
if ! grep -qF "\"$version\"" "$cask" || ! grep -qF "\"$sum\"" "$cask"; then
    echo "error: the cask doesn't have the lines to change" >&2
    exit 1
fi
if git -C "$work" diff --quiet; then
    echo "The Homebrew cask is at $version already"
    exit 0
fi
git -C "$work" -c user.name="$(git config user.name)" -c user.email="$(git config user.email)" \
    commit --quiet --all --message "feat: update UltraFine Wake to $version"
git -C "$work" push --quiet
echo "Updated the Homebrew cask to $version"
