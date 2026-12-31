# Landing page

Plain HTML, CSS and JavaScript, with no build step and no outside requests. To see it, run `python3 -m http.server` in this folder and open the address it prints.

- `index.html` the words
- `style.css` the look
- `ride.js` loads the pictures, draws the taxi and its roof board, and sets the light through the day
- `stage.js` moves the ride as you scroll
- `app.js` starts the real app inside the page, only when someone asks for it
- `page.js` the month, the banks and the fare
- `release.js` **change this for a new release**: version, file sizes and download links

Two folders are made by a script. Change the source, not the result:

- `img/taxi` and `img/street` are painted by the scripts in `../art`. Browsers get the small AVIF copies, and WebP if they cannot read AVIF
- `app` is the real SantimMap app, built for the browser by `../demo/build.sh`. Run it again after a change to the app, so the page shows the new version. Its bank messages are invented and live only in memory.

The QR code always opens the latest release. Every payment and person shown is invented. The fonts in `fonts` are under the SIL Open Font License.
