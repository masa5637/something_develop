// ARCANA Card Battle — Lobby

function showPanel(type) {
  document.getElementById('mode-cards').style.display = 'none';
  document.getElementById('cpu-panel').classList.remove('visible');
  document.getElementById('online-panel').classList.remove('visible');
  document.getElementById(type + '-panel').classList.add('visible');
}

function hidePanel(type) {
  document.getElementById('mode-cards').style.display = 'flex';
  document.getElementById(type + '-panel').classList.remove('visible');
}

function selectDiff(el, level) {
  document.querySelectorAll('.diff-btn').forEach(function (b) {
    b.classList.remove('active');
  });
  el.classList.add('active');
  document.getElementById('difficulty-input').value = level;
  document.getElementById('start-cpu-btn').classList.add('visible');
}

function switchRoomTab(tab) {
  document.getElementById('tab-create').classList.toggle('active', tab === 'create');
  document.getElementById('tab-join').classList.toggle('active', tab === 'join');
  document.getElementById('room-create').classList.toggle('visible', tab === 'create');
  document.getElementById('room-join').classList.toggle('visible', tab === 'join');
}

// onclick 属性から呼べるようにグローバルに公開
window.showPanel = showPanel;
window.hidePanel = hidePanel;
window.selectDiff = selectDiff;
window.switchRoomTab = switchRoomTab;