// Docusaurus configuration for the shtuff documentation website (spec 012).
// The pages are the Markdown files in ../docs, so the docs do not depend on Docusaurus.
// Run `sh prepare-docs.sh` (or `npm run build`) first: it writes the generated
// reference and the migration page into ../docs.

const fs = require('fs');
const path = require('path');
const { themes } = require('prism-react-renderer');

// Released versions, by minor line, newest first (written by snapshot-version.sh).
// The newest is served at the site root; the development branch is "Next".
const versionsFile = path.join(__dirname, 'versions.json');
const hasVersions = fs.existsSync(versionsFile) && JSON.parse(fs.readFileSync(versionsFile, 'utf8')).length > 0;

/** @type {import('@docusaurus/types').Config} */
const config = {
  title: 'shtuff',
  tagline: 'One shell framework for bash, zsh, dash, and ash',
  url: 'https://rmayobre.github.io',
  baseUrl: '/shtuff/',
  organizationName: 'rmayobre',
  projectName: 'shtuff',
  trailingSlash: false,

  onBrokenLinks: 'throw',
  onBrokenAnchors: 'throw',
  onDuplicateRoutes: 'throw',

  // Plain CommonMark for .md files, so text such as <name> or {x} in the docs is not
  // read as JSX.
  markdown: {
    format: 'detect',
    hooks: { onBrokenMarkdownLinks: 'throw' },
  },

  i18n: { defaultLocale: 'en', locales: ['en'] },

  presets: [
    [
      'classic',
      /** @type {import('@docusaurus/preset-classic').Options} */
      ({
        docs: {
          path: '../docs',
          routeBasePath: '/',
          sidebarPath: require.resolve('./sidebars.js'),
          versions: hasVersions ? { current: { label: 'Next', path: 'next', banner: 'unreleased' } } : undefined,
        },
        blog: false,
        pages: false,
        theme: { customCss: require.resolve('./src/css/custom.css') },
      }),
    ],
  ],

  themeConfig:
    /** @type {import('@docusaurus/preset-classic').ThemeConfig} */
    ({
      navbar: {
        title: 'shtuff',
        items: [
          { type: 'docsVersionDropdown', position: 'right' },
          { href: 'https://github.com/rmayobre/shtuff', label: 'GitHub', position: 'right' },
        ],
      },
      footer: {
        style: 'dark',
        copyright: 'shtuff is released under the license in its repository.',
      },
      prism: {
        theme: themes.github,
        darkTheme: themes.dracula,
        additionalLanguages: ['bash'],
      },
    }),
};

module.exports = config;
