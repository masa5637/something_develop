// ARCANA Card Battle — Lobby

// CPU対戦: モード選択の横に準備パネルを出す / オンライン対戦: 画面全体を部屋の作成・参加に切り替える
function showPanel(type) {
  document.getElementById('cpu-panel').classList.remove('visible');
  document.getElementById('online-panel').classList.remove('visible');
  document.getElementById(type + '-panel').classList.add('visible');
  document.getElementById('mode-cards').style.display = type === 'online' ? 'none' : '';
  document.querySelectorAll('.mode-card').forEach(function (c) {
    c.classList.toggle('is-selected-mode', c.id === 'mode-card-' + type);
  });
}

function hidePanel(type) {
  document.getElementById('mode-cards').style.display = '';
  document.getElementById(type + '-panel').classList.remove('visible');
  document.querySelectorAll('.mode-card').forEach(function (c) { c.classList.remove('is-selected-mode'); });
}

function selectDiff(el, level) {
  document.querySelectorAll('.diff-btn').forEach(function (b) {
    b.classList.remove('active');
    b.classList.remove('is-on');
  });
  el.classList.add('active');
  el.classList.add('is-on');
  document.getElementById('difficulty-input').value = level;
  var start = document.getElementById('start-cpu-btn');
  start.classList.add('visible');
  start.disabled = false;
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

// ホームの「CPU対戦」「オンライン対戦」ボタン（/lobby?mode=cpu など）から来たら、そのパネルを開く
document.addEventListener("DOMContentLoaded", function () {
  var mode = new URLSearchParams(location.search).get("mode");
  if ((mode === "cpu" || mode === "online") && document.getElementById(mode + "-panel")) {
    showPanel(mode);
  }
});
