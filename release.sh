#!/bin/bash
# Build the last commit as a signed release that Apple has notarized, and leave the zip in .build/.
# With --publish, also create the GitHub release for the version in Info.plist.
# Needs the maintainer's Developer ID and a notarytool login saved in the keychain. NOTARY_PROFILE
# names the login.
set -euo pipefail

if [[ $# -gt 1 || ($# -eq 1 && $1 != --publish) ]]; then
    echo "usage: $0 [--publish]" >&2
    exit 2
fi
publish=$#

cd "$(dirname "$0")"
profile="${NOTARY_PROFILE:-trampoline}"
commit="$(git rev-parse HEAD)"
version="$(git show "$commit:Info.plist" | plutil -extract CFBundleShortVersionString raw -)"
tag="v$version"

if ((publish)); then
    git fetch --quiet --tags origin main
    main="$(git rev-parse origin/main)"
    changes="$(git status --porcelain)"
    if [[ -n $changes || $commit != "$main" ]]; then
        echo "error: commit and push everything to main first" >&2
        exit 1
    fi
    if gh release view "$tag" >/dev/null 2>&1; then
        echo "error: $tag has a release or a draft already; raise the version in Info.plist or" \
            "delete the draft" >&2
        exit 1
    fi
    # A run that failed after pushing the tag can be repeated for the same commit.
    tagged="$(git ls-remote origin "refs/tags/$tag" | cut -f 1)"
    if [[ -n $tagged && $tagged != "$commit" ]]; then
        echo "error: the tag $tag names another commit; raise the version in Info.plist" >&2
        exit 1
    fi
    if [[ $(gh api "repos/{owner}/{repo}/immutable-releases" --jq .enabled) != true ]]; then
        echo "error: turn on immutable releases in the repository's settings first" >&2
        exit 1
    fi
fi

# Built from a copy of the commit, so nothing that changes in this folder meanwhile gets in.
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
git archive "$commit" | tar -x -C "$work"
app="$work/.build/UltraFine Wake.app"
zip="$work/UltraFine-Wake-$version.zip"

"$work/test.sh"
ARCHS="arm64 x86_64" "$work/build.sh"
signature="$(codesign -dv --verbose=2 "$app" 2>&1)"
if [[ $signature != *"Authority=Developer ID Application"* ]]; then
    echo "error: the Developer ID for signing is not in the keychain" >&2
    exit 1
fi

ditto -c -k --keepParent "$app" "$zip"
xcrun notarytool submit "$zip" --keychain-profile "$profile" --wait
# Fails unless Apple accepted the app. The ticket goes into the app, so the zip has to be made again.
xcrun stapler staple "$app"
rm "$zip"
ditto -c -k --keepParent "$app" "$zip"
spctl --assess --type execute --verbose "$app"
mkdir -p .build
cp "$zip" .build/
echo "Ready: .build/$(basename "$zip"), from commit $commit"

if ((publish)); then
    git fetch --quiet origin main
    if [[ $(git rev-parse origin/main) != "$commit" ]]; then
        echo "error: main has moved on since the build; not published" >&2
        exit 1
    fi
    # GitHub's notes credit every pull request already, so the "New Contributors" section goes.
    notes="$(gh api "repos/{owner}/{repo}/releases/generate-notes" -f tag_name="$tag" \
        -f target_commitish="$commit" --jq .body |
        awk '/^## New Contributors/ { skip = 1; next }
            skip && /^(## |\*\*Full Changelog\*\*)/ { skip = 0 } !skip')"
    # A release takes over a tag that exists already, whatever commit it names. Pushing the tag first
    # fails if somebody else has made one for another commit.
    git push --quiet origin "$commit:refs/tags/$tag"
    # Uploads the zip to a draft and then publishes it. From then on GitHub locks the zip and the tag.
    gh release create "$tag" "$zip" --verify-tag --title "$version" --notes "$notes"
    # GitHub signs the release a moment after it is published.
    for _ in $(seq 1 12); do
        if gh release verify "$tag" && gh release verify-asset "$tag" "$zip"; then
            if ! "$work/update-tap.sh" "$tag"; then
                echo "error: $tag is published, but the Homebrew cask is not updated;" \
                    "run ./update-tap.sh again" >&2
                exit 1
            fi
            exit 0
        fi
        sleep 5
    done
    echo "error: $tag is published, but GitHub's signature on it could not be verified" >&2
    exit 1
fi
