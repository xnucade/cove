// The keyboard shortcut overlay (Meta+/, `cove-control --shortcuts`): a curated list of the
// shortcuts worth knowing, each read from kglobalshortcutsrc so a changed shortcut shows as
// changed, falling back to the default when the user (or Plasma) never wrote one down.
#pragma once

#include <QObject>
#include <QVariantList>

class Shortcuts : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList groups READ groups CONSTANT)

public:
    using QObject::QObject;
    // [{ title, items: [{ label, keys: ["Meta", "D"] }] }]; shortcuts switched off are left out.
    QVariantList groups() const;
};
