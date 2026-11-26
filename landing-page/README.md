# Newt landing page

A responsive, standalone static website for the Newtv1 macOS app, ready to host on Vercel. All page source and deployable assets live in `dist/`. No dependencies, API keys, or build step are required.

## Deploy to Vercel

### From GitHub

1. Push this repository to GitHub.
2. Import the repository in Vercel as a new project.
3. Set **Root Directory** to `landing-page`.
4. Click **Deploy**.

The included `vercel.json` selects the **Other** framework preset, skips installation and building, and serves `dist/`. If you upload only the contents of `landing-page` as a separate repository, keep Root Directory at the repository root instead.

### From your terminal

Run from the parent project directory:

```sh
cd landing-page
npx vercel --prod
```

Sign in and select your Vercel account/project when prompted. The deployment uses `vercel.json` automatically.

## Preview

From this directory, run `python3 -m http.server 4173 --directory dist`, then open `http://localhost:4173`.

## Edit

- `dist/index.html`: page copy, product illustrations, FAQs, and download dialog.
- `dist/styles.css`: responsive layouts and visual design.
- `dist/app.js`: command examples, notch finishes, mobile navigation, and dialog behavior.
- `dist/assets/`: favicon and the current Apple silicon installer with its checksum.

The product illustrations are interactive HTML/CSS demos; they do not access the microphone or control the visitor's computer. Typography uses Google Fonts with system fallbacks.

## Update the installer

Copy the new DMG and checksum into `dist/assets/`, then update the version, file size, download links, and early-access notes in `dist/index.html`. The included v0.13.2 DMG uses ad hoc signing and is not notarized; the download dialog explains this before the file link.

## Hosting configuration

`vercel.json` configures the Vercel deployment. `.vercelignore` excludes documentation and the metadata from the earlier Sites preview; the website has no dependency on that service. Keep the installer and its checksum in `dist/assets/` so download links work on Vercel.
