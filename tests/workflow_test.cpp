// Run the shipping QML and controller against a deterministic, in-memory USB adapter.
#include "controller.hpp"
#include "axis_monitor.hpp"
#include <QQmlExpression>
#include <QQuickWindow>
#include <QQuickItem>
#include <QTemporaryDir>
#include <QElapsedTimer>
#include <QThread>
#include <QKeyEvent>
#include <atomic>

namespace {
std::array<Reading,4> profiles;
int active=0;
HardwareSettings global{0,0,0,0,0,1,2,14,0,0,0};
std::atomic_bool failNext=false;
std::atomic_bool denyNext=false;
int writes=0, previewReads=0;
bool partialHardware=false;
int brightness=0;
}

namespace padloom {
int readController(Query query,Reading &out) {
    if (denyNext.exchange(false)) return LIBUSB_ERROR_ACCESS;
    if (failNext.exchange(false)) return LIBUSB_ERROR_IO;
    out=profiles[active];
    if(query==Query::identify) out.header[3]=0;
    return 0;
}
bool canEditMapping(GamepadButton,const Reading &r) {return supportedProfile(r);}
int applyProfile(const Reading &,ProfileBytes bytes,Reading &out,bool) {
    ++writes;
    if(ProfileV31::decode(bytes,profiles[active].profile)!=ProfileStatus::ok) return LIBUSB_ERROR_IO;
    out=profiles[active]; return 0;
}
int previewSlot(const Reading &,int slot,Reading &out) {++previewReads;out=profiles.at(slot-1);return 0;}
int selectSlot(const Reading &,int slot,Reading &out) {active=slot-1;out=profiles.at(active);return 0;}
int listSlots(const Reading &,ProfileList &result,const std::function<void(int)> &progress) {
    for(int i=0;i<4;++i) {progress(i+1);result[i]=profiles[i].profile;} return 0;
}
int hardwareSettings(const Reading &,HardwareSettings &out) {out=global;return 0;}
int applyHardwareSettings(const Reading &,const HardwareSettings &base,const HardwareSettings &desired,HardwareSettings &out,int &verified) {
    if(base!=global) return LIBUSB_ERROR_BUSY;
    if(partialHardware) {partialHardware=false; global[5]=desired[5]; verified=1; return LIBUSB_ERROR_IO;}
    ++writes; verified=1; out=global=desired; return 0;
}
int readLights(const Reading &reading,Lights &out) { if (reading.header!=profiles[active].header) return LIBUSB_ERROR_BUSY; out={}; out[1]=2; out[6]=brightness; out[7]=1; out[8]=5; for(int i=0;i<10;++i) out[20+i*3]=100; return 0; }
int saveLights(const Reading &,const Lights &,const Lights &,Reading &out) {out=profiles[active];++writes; return 0;}
}

int main(int argc,char **argv) {
    QGuiApplication app(argc,argv);
    QTemporaryDir temp;
    qputenv("XDG_DATA_HOME",temp.path().toUtf8());
    qputenv("XDG_CONFIG_HOME",temp.path().toUtf8());
    for(int i=0;i<4;++i) {
        auto &p=profiles[i]; p.header=editableDevice; p.header[3]=i+1; p.profile.name[0]=u'A'+i;
        p.profile.prefix[0]=1; p.profile.prefix[1]=3; p.profile.prefix[2]=83;
        p.profile.prefix[115]=127;
    }
    Controller controller;
    AxisMonitor monitor;
    monitor.setHostMapping(4,KEY_SPACE);
    if (monitor.hostMapping(4)!=KEY_SPACE || monitor.hostMapping(-1)!=0) return 27;
    monitor.setHostMapping(4,KEY_POWER);
    if (monitor.hostMapping(4)!=KEY_SPACE) return 27;
    monitor.setHostProfile(1);
    if (monitor.hostMapping(4)!=0) return 27;
    monitor.setHostMapping(4,BTN_LEFT);
    monitor.setHostProfile(2);
    if (monitor.hostMapping(4)!=0) return 27;
    monitor.setHostProfile(1);
    if (monitor.hostMapping(4)!=BTN_LEFT || monitor.hostMappingActive()) return 27;
    monitor.setHostMapping(4,0);
    monitor.setHostProfile(0);
    if (monitor.hostMapping(4)!=KEY_SPACE) return 27;
    monitor.setHostMapping(4,0);
    QQmlApplicationEngine engine;
    int warnings=0;
    QObject::connect(&engine,&QQmlEngine::warnings,[&](const QList<QQmlError> &list){warnings+=list.size();for(const auto &e:list) fprintf(stderr,"%s\n",qPrintable(e.toString()));});
    engine.rootContext()->setContextProperty("controller",&controller);
    engine.rootContext()->setContextProperty("axisMonitor",&monitor);
    const auto backupPath=temp.filePath("Perfil de torneio.bin");
    engine.rootContext()->setContextProperty("backupPath",backupPath);
    engine.load(QUrl::fromLocalFile(QString::fromLocal8Bit(argv[1])));
    if(engine.rootObjects().isEmpty()) return 1;
    auto *root=engine.rootObjects().first();
    auto eval=[&](const QString &code) {
        QQmlExpression expr(qmlContext(root),root,code);
        auto value=expr.evaluate();
        if(expr.hasError()) qFatal("%s: %s",qPrintable(code),qPrintable(expr.error().toString()));
        return value;
    };
    auto settle=[&] {
        QElapsedTimer time;time.start();
        do {
            app.processEvents();
            if (controller.busy()) QThread::msleep(1);
        } while ((controller.busy() || root->property("lightingReadQueued").toBool()) && time.elapsed()<5000);
        app.processEvents();
        if (controller.busy() || root->property("lightingReadQueued").toBool()) qFatal("worker timed out");
    };
    auto check=[&](const char *code) {
        if(!eval(code).toBool()) qFatal("Workflow assertion: %s",code);
    };
    settle();
    check("controller.slot===1 && controller.editable");
    auto waitForVisualState = [&](const char *state) {
        QElapsedTimer timer;
        timer.start();
        do {
            app.processEvents();
            if (eval(state).toBool()) return;
            QThread::msleep(2);
        } while (timer.elapsed()<3000);
        qFatal("Visual transition timed out: %s", state);
    };
    eval("page=1");
    check("pageReveal.running && pageContents.opacity<1 && pageOffset.y>0");
    eval("openMappingEditor(0)");
    check("mappingDialog.visible && !mappingDialog.opened && mappingDialog.scale<1");
    waitForVisualState("mappingDialog.opened && mappingDialog.opacity===1 && mappingDialog.scale===1 && !pageReveal.running");
    check("pageContents.opacity===1 && pageOffset.y===0");
    eval("mappingDialog.close()");
    check("mappingDialog.visible && !mappingDialog.opened");
    waitForVisualState("!mappingDialog.visible");

    eval("Theme.motionEnabled=false; page=0; openMappingEditor(0)");
    check("mappingDialog.opened && mappingDialog.scale===1 && !pageReveal.running");
    eval("mappingDialog.close()");
    check("!mappingDialog.visible");

    check("controller.slotNames[0].endsWith('A') && controller.slotNames[1].endsWith('B') && controller.slotNames[2].endsWith('C') && controller.slotNames[3].endsWith('D')");
    controller.exportFile(backupPath);
    QDir backupDir(controller.backupFolder());
    if(!backupDir.mkpath(".") || !QFile::copy(backupPath,backupDir.filePath("slot-2-example.bin"))) return 18;
    eval("historyItems=controller.backupHistory()");
    check("historyItems.length===1 && historyItems[0].slot===2 && !historyItems[0].lighting && historyItems[0].modified.length>0");
    check("backupHistory.matches.length===0");
    eval("chosenSlot=2"); check("backupHistory.matches.length===1 && !backupHistory.canReview");
    eval("chosenSlot=1");
    eval(R"JS(historyItems=Array.from({length:5}, (_, index)=>({
        slot:index===0 ? 1 : 2, lighting:index!==0,
        modified:"25/11/2026 10:00:00", label:"Cópia "+index, path:"/mock/backup-"+index
    })))JS");
    check("backupHistory.matches.length===1 && !backupHistory.typeVisible");
    eval("backupHistory.setScope(1); backupHistory.pageIndex=1");
    check("backupHistory.matches.length===5 && backupHistory.typeVisible && backupHistory.pages===2");
    eval("backupHistory.setType(2)");
    check("backupHistory.matches.length===4 && backupHistory.matches.every(entry=>entry.lighting) && backupHistory.pageIndex===0");
    eval("backupHistory.pageIndex=1; backupHistory.setScope(0)");
    check("backupHistory.matches.length===0 && backupHistory.pageIndex===0 && backupHistory.emptyState.action==='type'");
    eval("backupHistory.applyEmptyAction()");
    check("backupHistory.matches.length===1 && !backupHistory.matches[0].lighting");
    eval("historyItems=controller.backupHistory()");
    check("backupHistory.matches.length===0 && backupHistory.emptyState.action==='scope'");
    eval("backupHistory.reviewRequested(backupPath,false,2)");
    check("confirmImport.visible && confirmImport.originSlot===2 && backupSummary.identical && backupSummary.fileName==='Perfil de torneio.bin'");
    eval("confirmImport.reject()");
    QFile changed(backupPath);
    if(!changed.open(QIODevice::ReadWrite) || !changed.seek(targetOffset(static_cast<GamepadButton>(0))) ||
       changed.write("\x05",1)!=1) return 16;
    changed.close();
    eval("previewFile(backupPath,false)");
    check("confirmImport.visible && confirmImport.originSlot===0 && !backupSummary.identical && backupSummary.summary.includes('Botões e turbo')");
    eval("confirmImport.reject()");
    if(writes) return 17;
    for(int slot=2;slot<=4;++slot) {
        controller.inspectSlot(slot);
        if(controller.busy() || controller.viewedSlot()!=slot || active!=0 || previewReads) return 11;
    }
    controller.inspectSlot(1);
    check("profileOverview.visible && !profileMap.visible");
    auto clickOverview = [&](const char *objectName) {
        const auto action=QStringLiteral(R"JS((function click(node) {
            if (node.objectName === '%1' && node.enabled && node.visible) {
                node.clicked();
                return true;
            }
            return Array.from(node.children).some(click);
        })(profileOverview))JS").arg(QString::fromLatin1(objectName));
        if (!eval(action).toBool()) qFatal("Overview control unavailable: %s",objectName);
    };
    clickOverview("overviewFeature1");
    check("page===1");
    eval("page=0");
    clickOverview("overviewHotspot4");
    check("profileMap.visible && !profileOverview.visible && profileMap.selected===4");
    eval("profileMapOpen=false");
    clickOverview("openProfileMap");
    check("profileMap.visible && !profileOverview.visible");
    // Navigate the face selector using actual key events, including focus transfer.
    check(R"JS((function focusSegment(item) {
        if(item.text==="Frente" && item.activeFocusOnTab) { item.forceActiveFocus(); return true }
        return Array.from(item.children).some(focusSegment)
    })(profileMap))JS");
    QKeyEvent right(QEvent::KeyPress,Qt::Key_Right,Qt::NoModifier);
    QCoreApplication::sendEvent(root,&right); app.processEvents();
    check("profileMap.rear && activeFocusItem.text==='Verso'");
    QKeyEvent left(QEvent::KeyPress,Qt::Key_Left,Qt::NoModifier);
    QCoreApplication::sendEvent(root,&left); app.processEvents();
    check("!profileMap.rear && activeFocusItem.text==='Frente'");
    eval("page=0; filesToggle.toggle()");
    check("filesToggle.checked && profileMap.activeSlot");
    eval("filesToggle.toggle(); chosenSlot=2; controller.inspectSlot(2)");
    check("!filesToggle.checked && !profileMap.activeSlot && profileMap.canEdit && controller.slot===1");
    check("activateProfile.visible && activateProfile.enabled && activateProfile.text==='Ativar slot 2'");
    auto activateSelectedSlot = [&] {
        eval("activateProfile.forceActiveFocus()");
        check("activateProfile.activeFocus");
        QKeyEvent press(QEvent::KeyPress,Qt::Key_Space,Qt::NoModifier);
        QKeyEvent release(QEvent::KeyRelease,Qt::Key_Space,Qt::NoModifier);
        QCoreApplication::sendEvent(root,&press);
        QCoreApplication::sendEvent(root,&release);
        settle();
    };
    activateSelectedSlot();
    check("page===0 && controller.slot===2 && chosenSlot===2 && profileMap.activeSlot && !activateProfile.visible");
    if(writes || active!=1) return 19;
    eval("chosenSlot=1; controller.inspectSlot(1)");
    activateSelectedSlot();
    check("page===0 && controller.slot===1 && profileMap.activeSlot");
    eval("profileMap.editRequested(0)");
    check("page===0 && mappingDialog.visible && mappingDialog.modal && source.currentIndex===0");
    eval("mappingDialog.close()");

    auto theme=root->findChild<QQuickItem*>("themeSelector");
    auto refresh=root->findChild<QQuickItem*>("refreshProfiles");
    if(!theme || !refresh) return 12;
    denyNext=true; controller.checkFirmwareUpdate();
    check("controller.firmwareCheckBusy");
    settle();
    check("!controller.firmwareCheckBusy && controller.firmwareCheckStatus.includes('Acesso USB negado')");
    check("controller.usbAccessDenied && controller.stale && !controller.editable");
    auto *grantAccess=root->findChild<QQuickItem*>("grantUsbAccess");
    if (!grantAccess || !grantAccess->isVisible() || !grantAccess->isEnabled()) return 29;
    controller.readProfile(); settle();
    check("!controller.usbAccessDenied && controller.editable");
    if (grantAccess->isVisible()) return 29;
    auto settleSimulation=[&] {
        QElapsedTimer time;
        time.start();
        while(controller.firmwareSimulationRunning() && time.elapsed()<3000) {
            app.processEvents();
            QThread::msleep(1);
        }
        if (controller.firmwareSimulationRunning()) qFatal("firmware simulation timed out");
    };
    auto *simulateButton=root->findChild<QQuickItem*>("simulateFirmware");
    auto *toggleSimulation=root->findChild<QQuickItem*>("toggleFirmwareSimulation");
    eval("page=9; device.tab=2");
    if (!simulateButton || !toggleSimulation || simulateButton->isVisible()) return 28;
    toggleSimulation->setProperty("checked",true);
    if (!simulateButton->isVisible() || !QMetaObject::invokeMethod(simulateButton,"clicked")) return 28;
    check("controller.firmwareSimulationRunning && !controller.busy");
    settleSimulation();
    check("controller.firmwareSimulationProgress===100 && controller.firmwareSimulationStatus.includes('Dados conferidos')");
    controller.simulateFirmwareUpdate(true);
    settleSimulation();
    check("controller.firmwareSimulationStatus.includes('não confere') && controller.slot===1");
    controller.simulateFirmwareUpdate(false);
    controller.cancelFirmwareSimulation();
    check("!controller.firmwareSimulationRunning && controller.firmwareSimulationProgress===0");
    eval("page=1");
    auto gap=[&]{return refresh->x()-theme->x()-theme->width();};
    const auto idleGap=gap();
    controller.readProfile();
    auto *window=qobject_cast<QQuickWindow*>(root);
    window->contentItem()->polish();
    window->update();
    if(idleGap<24 || gap()!=idleGap) return 13;
    settle(); if(gap()!=idleGap) return 14;
    eval("page=1; selectedTarget=5; rememberMapping(); source.currentIndex=1; controller.selectButton(1); Theme.dark=!Theme.dark; source.currentIndex=0; controller.selectButton(0)");
    check("selectedTarget===5 && Drafts.keys.length===1");
    controller.identify(); settle(); check("controller.slot===1 && selectedTarget===5");
    failNext=true; controller.readProfile(); settle(); check("controller.stale && !controller.editable && selectedTarget===5");
    controller.applyMapping(5); if(writes) return 2;
    controller.readProfile(); settle(); check("controller.editable && selectedTarget===5");
    controller.switchSlot(2); settle(); check("controller.slot===2 && selectedTarget===0");
    check("reviewAction('1/mapping/0').includes('Ativar Slot 1')");
    eval("previewDraft('1/mapping/0')");check("localDraft.visible && controller.slot===2 && !controller.busy");eval("localDraft.close()");
    eval("openDraft('1/mapping/0')"); settle(); check("controller.slot===1 && selectedTarget===5");
    controller.applyMapping(5); settle(); check("controller.currentTarget===5 && !Drafts.keys.length");
    eval("page=2; settings.put(1,127)"); check("settings.problem.length>0");
    eval("page=6; (function openCapture(item) { if (item.text === 'Gravar…' && item.enabled) { item.clicked(); return true } return Array.from(item.children).some(openCapture) })(macroPanel)");
    auto *captureDialog = root->findChild<QObject*>("macroCaptureDialog");
    auto *applyCapture = root->findChild<QObject*>("applyMacroCapture");
    if (!captureDialog || !applyCapture || !captureDialog->property("visible").toBool()) return 25;
    monitor.transition(4,true,100000);
    monitor.transition(4,false,132000);
    monitor.transition(5,true,160000);
    if (!applyCapture->property("enabled").toBool()
        || !QMetaObject::invokeMethod(applyCapture,"clicked")) return 26;
    check("macroPanel.encoded === '0 4 +\\n30 4 -\\n60 5 +\\n70 5 -'");
    eval("macroPanel.undo()");
    eval("page=6; macroPanel.append(true)"); check("macroPanel.steps.length===2 && macroPanel.capacity===64");
    eval("macroPanel.moveSelection(0)");
    QKeyEvent lastEvent(QEvent::KeyPress,Qt::Key_End,Qt::NoModifier);
    QCoreApplication::sendEvent(qobject_cast<QQuickWindow*>(root),&lastEvent);
    check("macroPanel.selected===1 && !macroPanel.event.down");
    eval("page=7"); settle();
    check("lights.loaded && controller.lightPalette[0]==='#ff0000'");
    eval("page=6");
    brightness=30;
    eval("page=7"); settle();
    check("lights.current[1]===30");
    controller.switchSlot(2); settle();
    check("controller.slot===2 && lights.loaded && lights.current[1]===30");
    eval("page=6");
    active=0;
    brightness=0;
    eval("page=7"); settle();
    check("controller.slot===1 && lights.loaded && lights.current[1]===0");
    eval("page=7; lights.setMode(2); page=9; controller.queryHardware()"); settle();
    eval("device.change(0,1)"); check("device.values[5]===2 && controller.hardware[5]===1");
    if(writes!=1) return 3;
    eval("device.openConfirmation()"); check("device.confirming"); eval("device.cancelChanges()"); check("!device.confirming && controller.hardware[5]===1");
    eval("device.openConfirmation(); device.confirmChanges()"); settle();
    check("controller.hardware[5]===2 && !Drafts.keys.includes(device.key)");
    // Identical LED colors and effect produce exactly the bytes already on the device.
    eval("page=7; lights.setMode(5)"); check("!lights.dirty");
    eval("lights.setColor('#123456'); lights.setMode(0)");
    check("!lights.dirty && lights.previewMode===5 && lights.previewColors[0]==='#ff0000'");
    eval("lights.setMode(3)");
    check("lights.previewColors[0]==='#123456'");
    eval("lights.setMode(6)"); check("lights.previewColors.length===0");
    eval("lights.setMode(3); page=6; controller.readProfile()"); settle();
    brightness=42;
    eval("openDraft('1/light/0')"); settle();
    check("conflict.visible && conflictKey==='1/light/0' && conflictText(false).includes('42%')");
    eval("conflict.close(); Drafts.drop('1/light/0')");
    controller.queryHardware();settle();
    eval("device.change(2,1); controller.readProfile()");settle();
    global[7]=16;
    eval("openDraft(device.key)");settle();
    check("conflict.visible && conflictKey===device.key");
    eval("conflict.close(); Drafts.drop(device.key); device.reload(); device.change(0,2); device.change(1,0); device.change(2,3)");
    partialHardware=true;
    eval("device.apply()");settle();check("device.recovering && controller.stale");
    global[7]=18;
    controller.readProfile();settle();
    check("!device.recovering && device.report.includes('Aplicado') && device.report.includes('Pendente') && device.report.includes('Divergente')");
    check("device.values[5]===4 && device.values[6]===1 && device.values[7]===18");
    eval("device.apply()"); settle(); check("controller.hardware[6]===1 && controller.hardware[7]===18");
    controller.saveMacro(0,1,"0 4 +\n100 4 -",false);settle();
    eval("selectedTarget=5; requestMapping()");check("macroChoice.visible");
    eval("macroChoice.close(); saveMapping(false)");settle();
    check("controller.currentTarget===5 && controller.macroFor(0).exists && !controller.macroFor(0).active");
    controller.saveMacro(0,1,"0 4 +\n100 4 -",false);settle();check("controller.macroFor(0).active");
    eval("selectedTarget=4; saveMapping(true)");settle();check("controller.currentTarget===4 && !controller.macroFor(0).exists");
    eval("page=1; testMapping()");check("page===8 && testDestination===4 && !testPassed");
    monitor.outputPressed(5);check("!testPassed");monitor.outputPressed(4);check("testPassed");
    eval("livePanel.axes=[{minimum:-100,maximum:100,raw:-50},{minimum:-100,maximum:100,raw:70},{minimum:-100,maximum:100,raw:0},{minimum:-100,maximum:100,raw:0},{minimum:0,maximum:255,raw:128},{minimum:0,maximum:255,raw:255}]");
    check("livePanel.connected");
    auto liveText=[&](const char *label) {
        return eval(QString("(function find(node){return node.visible && (node.text==='%1' || Array.from(node.children).some(find))})(livePanel)").arg(label)).toBool();
    };
    eval("livePanel.pressedKeys=[]; livePanel.lastKey=-1");
    if(!liveText("Leitura ativa") || !liveText("Ainda sem saída") || !liveText("Nenhum") ||
       !liveText("50%") || !liveText("100%") || liveText("LX")) return 15;
    check(R"JS((function() {
        function testButton(node) {
            if (node.text === "Testar circularidade") return node;
            for (const child of node.children) {
                const button = testButton(child);
                if (button) return button;
            }
            return null;
        }
        const button = testButton(livePanel);
        if (!button) return false;
        const original = livePanel.axes;
        button.clicked();
        for (let i = 0; i < 12; ++i) {
            const angle = (i + 0.5) * Math.PI / 6;
            const next = Array.from(original);
            next[0] = {minimum: -100, maximum: 100, raw: 100 * Math.cos(angle)};
            next[1] = {minimum: -100, maximum: 100, raw: 100 * Math.sin(angle)};
            livePanel.axes = next;
        }
        livePanel.axes = original;
        return !button.parent.recording && button.parent.covered === 12
            && button.parent.errorPercent < 0.01;
    })())JS");
    eval("livePanel.pressedKeys=[4,5]; livePanel.lastKey=5; livePanel.duration=120");
    check("livePanel.lastOutput.startsWith(controller.buttons[5]) && livePanel.lastOutput.endsWith('120 ms')");
    if(!liveText("2 ativos") || !liveText("A") || !liveText("B")) return 22;
    eval("(function toggle(node){ if(node.text==='Mostrar valores brutos do Linux'){node.checked=true;return true}return Array.from(node.children).some(toggle)})(livePanel)");
    if(!liveText("LX") || !liveText("128")) return 16;
    auto *triggerGrid=root->findChild<QQuickItem*>("liveTriggerGrid");
    auto *rawGrid=root->findChild<QQuickItem*>("liveRawGrid");
    if(!triggerGrid || !rawGrid) return 23;
    const auto originalWidth=root->property("width");
    for(int width:{1100,690}) {
        root->setProperty("width",width);
        app.processEvents();
        qobject_cast<QQuickWindow*>(root)->grabWindow();
        const bool narrow=eval("livePanel.width < 560").toBool();
        if(triggerGrid->property("columns").toInt()!=(narrow ? 1 : 2) ||
           rawGrid->property("columns").toInt()!=(narrow ? 2 : 3)) return 24;
    }
    root->setProperty("width",originalWidth);
    eval("livePanel.axes=[]; livePanel.status='Aguardando reconexão…'");
    check("!livePanel.connected");
    if(!liveText("Sem entrada ao vivo") || !liveText("Aguardando reconexão…") ||
       liveText("Leitura ativa") || liveText("LX") || liveText("100%")) return 17;
    eval("page=0; profileMap.selected=4; profileMap.selectFirst()");check("profileMap.selected===4");
    eval("controller.readProfile(); close()");check("waitingClose.visible || !controller.busy");settle();
    for(bool dark:{true,false}) for(int width:{1860,1100,690}) {
        root->setProperty("width",width);root->setProperty("height",width==690?490:790);
        eval(dark?"Theme.dark=true":"Theme.dark=false");
        eval("page=0");
        app.processEvents();
        qobject_cast<QQuickWindow*>(root)->grabWindow();
        check("profileGrid.columns === 4");
        check(R"JS((function() {
            if (navigationItems.count !== pages.length) return false;
            for (let i = 0; i < navigationItems.count; ++i) {
                const button = navigationItems.itemAt(i).button;
                const position = button.mapToItem(navigationRail, 0, 0);
                if (!button.visible || position.y < 0 || position.y + button.height > navigationRail.height)
                    return false;
            }
            return true;
        })())JS");
        if (width==690) {
            auto pressNavKey = [&](int key) {
                QKeyEvent press(QEvent::KeyPress,key,Qt::NoModifier);
                QCoreApplication::sendEvent(root,&press);
                app.processEvents();
            };
            eval("navigationItems.itemAt(0).button.forceActiveFocus()");
            pressNavKey(Qt::Key_End);
            check("page===0 && activeFocusItem===navigationItems.itemAt(9).button");
            pressNavKey(Qt::Key_Up);
            check("page===0 && activeFocusItem===navigationItems.itemAt(8).button");
            pressNavKey(Qt::Key_Return);
            check("page===8 && activeFocusItem===navigationItems.itemAt(8).button");
            pressNavKey(Qt::Key_Home);
            check("page===8 && activeFocusItem===navigationItems.itemAt(0).button");
            pressNavKey(Qt::Key_Down);
            check("activeFocusItem===navigationItems.itemAt(1).button");
            pressNavKey(Qt::Key_Home);
            pressNavKey(Qt::Key_Return);
            check("page===0");
            app.processEvents();
            qobject_cast<QQuickWindow*>(root)->grabWindow();
        }
        // Every visible text line, including the active badge, must fit inside the card padding.
        check(R"JS((function() {
            function fits(node,tile) {
                if(!node.visible) return true;
                if(typeof node.text==="string") {
                    const p=node.mapToItem(tile,0,0);
                    if(p.x<tile.leftPadding-1 || p.y<tile.topPadding-1 ||
                       p.x+node.width>tile.width-tile.rightPadding+1 ||
                       p.y+node.height>tile.height-tile.bottomPadding+1) return false;
                }
                return Array.from(node.children).every(child=>fits(child,tile));
            }
            return [0,1,2,3].every(i=>{const tile=slotCards.itemAt(i);return fits(tile.contentItem,tile)});
        })())JS");
        for(int page=0;page<10;++page) {
            root->setProperty("page",page);
            app.processEvents();
            check("featureWorkspace.visible===(page>0) && featureWorkspace.feature===page");
        }
        eval("page=1");
        app.processEvents();
        qobject_cast<QQuickWindow*>(root)->grabWindow();
        if (width==1100) {
            check(R"JS((function() {
                const viewport = scroll.contentItem;
                const before = featureWorkspace.mapToItem(workArea, 0, 0);
                const previous = viewport.contentY;
                viewport.contentY = Math.min(110, viewport.contentHeight - viewport.height);
                const after = featureWorkspace.mapToItem(workArea, 0, 0);
                const result = workArea.pinGuide && featureWorkspace.parent === pinnedGuideSlot
                    && viewport.contentY > previous && after.x === before.x && after.y === before.y;
                viewport.contentY = previous;
                return result;
            })())JS");
        }
        if (width==690) {
            check("!workArea.pinGuide && featureWorkspace.parent===workspaceControls && featureWorkspace.compact");
            const auto mapPosition=eval("scroll.contentItem.contentY = Math.min(100, scroll.contentItem.contentHeight - scroll.contentItem.height); scroll.contentItem.contentY").toDouble();
            if (mapPosition<=0) return 32;
            check(R"JS((function clickButton(item) {
                if (item.objectName==="mappingButton12") { item.clicked(); return true }
                return Array.from(item.children).some(clickButton)
            })(scroll.contentItem))JS");
            app.processEvents();
            check("mappingDialog.visible && source.currentIndex===12 && mappingDialog.height<=height");
            if (eval("scroll.contentItem.contentY").toDouble()!=mapPosition) return 33;
            eval("mappingDialog.close()");
            app.processEvents();
            if (eval("scroll.contentItem.contentY").toDouble()!=mapPosition) return 34;
        }
        eval("page=2; featureWorkspace.openPage(3)");
        check("page===3 && featureWorkspace.feature===3");
        eval("page=9; device.tab=0");app.processEvents();
        auto *read=root->findChild<QQuickItem*>("readHardwareButton");
        auto *window=qobject_cast<QQuickWindow*>(root);
        if(!read || !read->isVisible() || read->mapToScene({0,0}).y()<0 ||
           read->mapToScene({0,read->height()}).y()>window->height()) return 8;
        read->forceActiveFocus();
        if(!read->hasActiveFocus()) return 9;
        QKeyEvent tab(QEvent::KeyPress,Qt::Key_Tab,Qt::NoModifier);
        QCoreApplication::sendEvent(root,&tab);app.processEvents();if(read->hasActiveFocus()) return 10;
    }
    const auto compatibleFirmware=profiles[active].header[2];
    profiles[active].header[2]=0x33;
    eval("page=1; controller.readProfile()");
    settle();
    eval("openMappingEditor(0)");
    check("controller.editable && mappingDialog.visible && mappingEditor.visible && controller.installedFirmware==='6.9.3.3'");
    profiles[active].header[2]=0x34;
    eval("page=0; controller.readProfile()");
    settle();
    auto *summary=root->findChild<QObject*>("connectionSummary");
    if (!summary || !summary->property("text").toString().contains("Somente leitura")) return 30;
    check("!controller.editable && profileMap.visible && profileAvailability.text.includes('6.9.3.4')");
    check("Array.from({length: 4},(_,i)=>slotCards.itemAt(i)).filter(card=>card.visible).length===1");
    eval("page=1");
    check("!mappingEditor.visible && activeAssignments.length===22");
    profiles[active].header[2]=compatibleFirmware;
    controller.readProfile(); settle();
    const auto previousDrafts=eval("JSON.stringify(Drafts.entries)").toString();
    eval("Drafts.entries={}; Drafts.put('1/name/0','A','Novo nome','Nome do perfil'); review.open(); review.discard('1/name/0')");
    check("review.visible && !Drafts.keys.length && undoDiscard.visible");
    eval("undoDiscard.clicked()");
    check("Drafts.entries['1/name/0'].value==='Novo nome' && !undoDiscard.visible");
    eval("review.close()");
    eval("Drafts.entries=(" + previousDrafts + ")");
    eval("page=0; controller.readProfile(); close(); closeAfterOperation=true"); settle();app.processEvents();
    check("review.visible && visible");
    fprintf(stderr,"QML warnings %d, verified writes %d\n",warnings,writes);
    return warnings || writes!=7;
}
