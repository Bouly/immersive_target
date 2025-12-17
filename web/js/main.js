import { createOption, clearOptions } from "./createOptions.js";

const optionsWrapper = document.getElementById("options-wrapper");
const body = document.body;
const eye = document.getElementById("eye");
const eyeicon = document.getElementById("eyeicon");

let currentOptions = [];

window.addEventListener("message", (event) => {
  clearOptions();

  switch (event.data.event) {
    case "visible": {
      if (event.data.state) {
        eye.classList.remove("active");
      }
      eyeicon.style.visibility = "hidden";
      body.style.visibility = event.data.state ? "visible" : "hidden";
      return;
    }

    case "leftTarget": {
      eyeicon.style.visibility = "hidden";
      eye.classList.remove("active");
      return;
    }

    case "setTarget": {
      eye.classList.add("active");
      eyeicon.style.visibility = "visible";
      currentOptions = event.data.options || [];

      if (currentOptions.length > 0) {
        currentOptions.forEach((data, index) => {
          createOption(data, index);
        });
      }
      return;
    }

    // Support ancien format (pour compatibilite)
    case "show": {
      body.style.visibility = "visible";
      return;
    }

    case "hide": {
      body.style.visibility = "hidden";
      eye.classList.remove("active");
      clearOptions();
      return;
    }

    case "setOptions": {
      currentOptions = event.data.options || [];
      if (currentOptions.length > 0) {
        eye.classList.add("active");
        currentOptions.forEach((data, index) => {
          createOption(data, index);
        });
      } else {
        eye.classList.remove("active");
      }
      return;
    }

    case "clear": {
      eye.classList.remove("active");
      clearOptions();
      return;
    }

    case "setSelected": {
      // Highlight l'option selectionnee (via molette)
      const options = optionsWrapper.querySelectorAll('li');
      const selectedIdx = event.data.state || 0;
      options.forEach((opt, idx) => {
        if (idx === selectedIdx) {
          opt.classList.add('selected');
        } else {
          opt.classList.remove('selected');
        }
      });
      return;
    }
  }
});
