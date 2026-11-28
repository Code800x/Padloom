pragma Singleton
import QtQml

QtObject {
    property var entries: ({})
    readonly property var keys: Object.keys(entries)
    function key(section, index) { return [controller.slot, section, index].join("/") }
    function drop(key) {
        if (!(key in entries)) return
        const next=Object.assign({},entries)
        delete next[key]
        entries=next
    }
    function put(key,base,value,label) {
        if (JSON.stringify(base)===JSON.stringify(value)) { drop(key); return }
        const next=Object.assign({},entries)
        next[key]={base:JSON.stringify(base),value:value,label:label}
        entries=next
    }
    function restore(key,base) {
        const item=entries[key]
        if (!item) return base
        const actual=JSON.stringify(base)
        if (JSON.stringify(item.value)===actual) { drop(key); return base }
        return item.base===actual ? item.value : base
    }
    function conflicts(key,base) {
        const item=entries[key]
        return !!item && item.base!==JSON.stringify(base) && JSON.stringify(item.value)!==JSON.stringify(base)
    }
}
