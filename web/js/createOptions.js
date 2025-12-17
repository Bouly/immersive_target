import { fetchNui } from './fetchNui.js';

const optionsWrapper = document.getElementById('options-wrapper');

function onClick() {
  // when nuifocus is disabled after a click, the hover event is never released
  this.style.pointerEvents = "none";

  fetchNui("select", { index: this.optionIndex, option: this.optionData });
  // is there a better way to handle this? probably
  setTimeout(() => (this.style.pointerEvents = "auto"), 100);
}

export function createOption(data, index) {
  if (data.hide) return;
  const option = document.createElement('li');

  option.innerHTML = `<a><i class="fa-fw ${data.icon || 'fa-solid fa-circle'} option-icon" style="color:${data.iconColor || 'white'}"></i>${data.label || data.name || 'Action'}</a>`;
  option.optionIndex = index;
  option.optionData = data;

  option.addEventListener("click", onClick);
  optionsWrapper.appendChild(option);
}

export function clearOptions() {
  optionsWrapper.innerHTML = '';
}
