#pragma once

#include <QtCore/QString>
#include <QtGui/QFont>
#include <QtGui/QFontDatabase>

// Loads the suits' font (fonts/suits.py) and has Qt take every character it
// lacks, i.e. all but the suits, from `fallback`: asking for the suits' family
// then gives the theme's font with our suits. False if the font can't load.
inline bool use_suits_font(const QString &file, const QString &fallback)
{
    const int id = QFontDatabase::addApplicationFont(file);
    if (id < 0)
        return false;
    for (const QString &family : QFontDatabase::applicationFontFamilies(id))
        QFont::insertSubstitution(family, fallback);
    return true;
}
