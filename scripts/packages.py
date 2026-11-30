"""Package manifests for archforge target installation."""

BASE_PACKAGES = [
    "base",
    "base-devel",
    "linux",
    "linux-lts",
    "linux-firmware",
    "git",
    "sudo",
    "fish",
    "networkmanager",
    "ufw",
]

DESKTOP_PACKAGES = [
    "plasma-meta",
    "sddm",
    "konsole",
    "dolphin",
]

IME_PACKAGES = [
    "fcitx5",
    "fcitx5-mozc",
    "fcitx5-configtool",
]

OFFICIAL_JP_FONTS = [
    "noto-fonts",
    "noto-fonts-cjk",
    "noto-fonts-emoji",
    "otf-ipafont",
    "otf-ipaexfont",
    "otf-ipamjfont",
]

AUR_REQUIRED_PACKAGES = [
    "google-chrome",
]

AUR_OPTIN_JP_FONTS = [
    "otf-hannari-mincho",
    "otf-harenosora-mincho",
    "otf-japanese-radicals-font",
    "otf-pretendard-jp",
    "otf-shippori-mincho",
    "otf-source-han-code-jp",
    "otf-takao",
    "otf-takaoex",
    "otf-takaomj",
    "otf-tenhamasen-font",
    "ttf-adobe-source-han-sans-jp-variables",
    "ttf-adobe-source-han-serif-jp-variables",
    "ttf-cherrybomb",
    "ttf-choc",
    "ttf-cica",
    "ttf-cinecaption",
    "ttf-genjyuu-gothic",
    "ttf-genshin-gothic",
    "ttf-hanazono",
    "ttf-ipa-mona",
    "ttf-kh-dotfont",
    "ttf-koruri",
    "ttf-mikachan",
    "ttf-misaki",
    "ttf-mona",
    "ttf-monapo",
    "ttf-mutsuki",
    "ttf-myrica",
    "ttf-myricam",
    "ttf-ohruri",
    "ttf-oradano-mincho",
    "ttf-osaka-sans-serif",
    "ttf-pretendard-jp",
    "ttf-ricty-diminished",
    "ttf-ricty-nerd",
    "ttf-rounded-mplus",
    "ttf-seto",
    "ttf-ume",
    "ttf-umeplus",
]


def get_official_packages() -> list[str]:
    """Return the deduplicated list of official repository packages."""
    seen: set[str] = set()
    ordered: list[str] = []
    for pkg in BASE_PACKAGES + DESKTOP_PACKAGES + IME_PACKAGES + OFFICIAL_JP_FONTS:
        if pkg not in seen:
            seen.add(pkg)
            ordered.append(pkg)
    return ordered


def get_aur_packages(include_optin_fonts: bool = False) -> list[str]:
    """Return AUR packages to install after yay is built."""
    packages = list(AUR_REQUIRED_PACKAGES)
    if include_optin_fonts:
        packages.extend(AUR_OPTIN_JP_FONTS)
    return packages
