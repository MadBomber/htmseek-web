# Websites in HTMseek: manual

With this plugin a collection can have a website as a source. You give one starting address; that page and the pages below it are read as text, found by the site's sitemap or, where it has none, by following its links. It adds a kind of source, five settings and two lists to narrow a search by. It adds no page, tab, panel, theme or domain of its own.

This appendix covers what the plugin adds. What holds for every source (schedules, the Sources page, what happens when a document changes) is in HTMseek's manual, on the page *Sources*.

HTMseek's manual is the folder `docs/` of [its repository](https://github.com/MadBomber/htmseek); the pages named here are pages of it.

## What it needs

- **No other plugin and no program.** It works in a collection of any domain.
- **Direct access to the internet.** The pages are asked for without a proxy. Where only a proxy leads outside, a website cannot be read.
- **A public site with `https://`.** No login, no cookies and no password are sent, so a page behind a login is not read.
- **No key and no account.** Every request says who asks, with the core setting `user_agent` (default `web-page-reader/1.0`). The part before the slash is the name that a site can address in its `robots.txt`.

## Where it shows

| Place | What you see |
|---|---|
| **Plugins** | A card **Website** (`htmseek-web`, source). It lists what you attach (*websites*), the facets *Site, Authors*, and, for an administrator, a link to its settings |
| **Sources > Attach a source** | The kind **Website** |
| **Settings** | A section `web` under *Sources*, headed **Websites** |
| **Search** | The lists **Site** and **Authors** in the column beside the results, in a collection that has a website for a source |

## Attaching a website

An administrator opens **Sources**, presses **Attach a source** and chooses **Website**.

| Field | Meaning | Default | Limits |
|---|---|---|---|
| **Name** | What the source is called in HTMseek | none | 80 characters; one name once in a collection |
| **Starting address** | Where reading starts. The hint reads: "Such as https://example.org/blog/. Only this page and those below it are read; for the whole site give https://example.org/" | none | see below |
| **Read it** | How often the site is read | every day | every 6 hours, every 12 hours, every day, every 3 days, every week |
| **New documents each time, at most** | New pages taken in one reading. The others come with the next ones | 50 | 1 to 1000 |
| **For this source only** | The other settings, for this one source. An empty field means "As the settings say" | | see *Settings* |

Press **Add and read it**. The first reading starts at once.

### What a starting address must be

The form refuses an address with one of these sentences:

| Sentence | What to do |
|---|---|
| "Starting address must be an address that begins with https://, such as https://example.org/" | Give the address with `https://`. A site that only has `http://` cannot be attached |
| "Starting address must not have a name or a password in it" | Take `name:password@` out |
| "Starting address must not name a port" | Take `:8080` or the like out. Only the usual port is read |
| "Starting address must be the address of a public website" | The server must have a public name with a dot in it. A number in place of a name, `localhost`, and names that end in `.local`, `.internal`, `.intranet`, `.lan`, `.home` or `.arpa` are refused. With the core setting `allow_intranet` on, a name in your own network is accepted, but not the server itself |
| "Starting address must be the address of a page, not of a file" | The address ends like a file, such as `.pdf`, `.xml` or `.jpg`. Give a page |
| "Starting address belongs to a source that is already here" | This collection reads that place already. Two spellings of one address count as one place |

### What "below" means

A page is below the starting address when it is on the same server and its path begins with the path of the start.

- `https://example.org/blog/` covers `https://example.org/blog/2026/ferns` and not `https://example.org/about`.
- A file name at the end of the start, such as `index.html` or `index.php`, does not count: `https://example.org/blog/index.html` covers the same pages as `https://example.org/blog/`.
- Another server is another site. `www.example.org` and `example.org` are two servers, and so are `blog.example.org` and `example.org`.
- Every address is read with `https://`, also where a link says `http://`.
- What only says where a reader came from is taken out of an address: `utm_…`, `fbclid`, `gclid`, `msclkid`, `mc_cid`, `mc_eid`.

## How the pages are found

Before anything else the site's `robots.txt` is asked for. Then one of two ways is taken.

**By the sitemap.** The sitemaps that `robots.txt` names are read, and those that they name. If none of them names a page below the start, `/sitemap.xml` at the root of the server is tried. Only sitemaps on the same server count. At most 50 sitemap files are read, each up to 10 million bytes unpacked and 50,000 entries, and no more are asked for once 50 million bytes are read. Packed sitemaps (`.gz`) are read.

**By the links.** Where no sitemap names a page below the start, the starting page is read and its links are followed, the nearest pages first. A link marked `nofollow` is not followed, nor are the links of a page that asks robots not to follow. At most 2,000 links of one page are followed.

In both ways a page is left out when `robots.txt` forbids it, when it is not below the start, or when its address ends like a file: pictures, PDFs, office files, archives, feeds, style sheets, scripts, sound and video.

## What is kept of a page

A page becomes one document, with its address as its place.

| Part | Where it comes from |
|---|---|
| Title | The heading of the text if there is only one, or else the title the page gives for sharing, or else its `<title>` without the name of the site, or else its address |
| Text | The part the page marks as its text, or else the part with most of its paragraphs. It is written as Markdown: headings, lists, quotes, code and tables. Links keep their words only. Pictures are not kept |
| Date | What the page says in its data for search engines, or a date in its address such as `/2026/03/04/`, or a date that stands by itself in an article |
| Authors | What the page says in the same data, in its head, or in a by-line. At most 500, and a name of at most 80 letters |
| Site | The name the site gives itself, or else the name of its server |

Left out of the text:

- menus, side bars, the header and footer of the page, forms, buttons, scripts, frames, video and sound;
- parts whose class or id is the name of something around a text, such as `sidebar`, `breadcrumbs`, `related`, `share`, `newsletter`, `cookie-banner` and `comments`. So the comments below an article are not kept. Such a part stays when it holds more than half of the text;
- what the page hides from its readers in a plain way: the attribute `hidden`, `aria-hidden="true"`, `display: none` in the element's own style, or in a rule of the page's own style sheet for a tag, a class or an id. Text in closed tabs and folded sections that is hidden like this is lost with it.

The hidden text is left out because it may be written for the models and not for people. This makes such text rarer. It keeps nobody out who wants to hide some: style sheets in other files, and rules that are less plain, are not looked at. Attach only sites that you trust, and see HTMseek's manual, the page *What a text can do*.

## Settings

An administrator finds them under **Settings**, in the section `web` (heading **Websites**). There each has its key for a name. In the form of a source, under **For this source only**, each has its title. All five can be set for one source.

| Key | Title in the source's form | Default | Smallest | Largest |
|---|---|---|---|---|
| `limit` | *New documents each time, at most* (a field of the form itself) | 50 | 1 | 1000 |
| `most_pages` | Pages looked at in one reading | 200 | 1 | 5000 |
| `depth` | Links to follow from the start | 3 | 0 | 20 |
| `least_letters` | Letters a page must have | 250 | 0 | 10000 |
| `pause_seconds` | Seconds between two requests | 2 | 1 | 60 |

- **`limit`**: new pages taken in one reading. The others come with the next ones.
- **`most_pages`**: pages of the site that one reading looks at. With a sitemap these are the pages that changed last, by the dates in the sitemap; pages without a date come last. A site with more pages than this number never has its older pages read until you raise it. It is less where waiting between the pages would take more than two hours: with 60 seconds between two requests, 120 pages.
- **`depth`**: how many links away from the starting address a page may be. Used only where the site has no sitemap. 0 reads the starting page alone.
- **`least_letters`**: pages with fewer letters of text are not kept, such as a search form or a line of welcome.
- **`pause_seconds`**: seconds from one answer of the site to the next request. If the site's `robots.txt` asks for a longer wait, that counts.

The same section holds five settings that the core gives every kind of source: `when_changed` (default *keep a version*), `when_deleted` (default *keep*), `reading_minutes` (60), `reading_megabytes` (100) and `relook_limit` (500). HTMseek's manual explains them, on the page *Sources*.

## Facets in Search

| List | What it holds | Where |
|---|---|---|
| **Site** | The name of the site, one value for a page | The column beside the results |
| **Authors** | The names of who wrote a page, any number | The column beside the results |

Both are offered in a collection that has a website for a source. With the plugin `htmseek-authors` the authors are in the **People** panel of a search instead, which counts persons, however their names are written. A click on a value narrows the search to it, as with every list there. Pages that say nothing of an author have none.

## What a reading costs

The plugin asks no model anything. It asks the website, one request at a time, and waits `pause_seconds` after each answer.

**A first reading by the sitemap** asks for `robots.txt`, for each sitemap file, and then for pages, the last changed first, until 50 new ones are taken or the pages of the listing are through. A page that gives nothing takes no place among the 50, so a reading can ask for more than 50 pages, and never for more than `most_pages`. With the defaults that is at most 200 pages and, with 2 seconds between them, about 7 minutes of waiting, beside the time the site needs to answer. A site with 200 pages is in after four readings at the earliest: wait for the schedule, or press **Read now**.

**A first reading by the links** has to read each page to find the next ones. It asks for up to `most_pages` pages while it follows the links, and stops following them after half of `reading_minutes`, which is 30 minutes by default. Of the pages it read, 50 new ones are taken; the reading says of the others that they are *left for the next time*.

**Later readings.**

- By the sitemap: a page whose date in the sitemap is as before is not asked for again. A page without a date there is asked for with what the server gave last time to know it by, so a server that answers "not changed" sends no text. At most 500 such pages are looked at in one reading (`relook_limit`).
- By the links: every page is asked for again in every reading, as the links can only be found in the pages. A site of 200 pages costs 200 requests each time. Choose a long time between readings for a site without a sitemap.

**What the models do afterwards.** Each page that is stored goes through the steps that every document goes through: it is cut into pieces where it is long, and the models make the embedding, tags, propositions and entities of each piece. That is the core's work and by far the longer part. The box on the right of the Sources page says how long what waits will take.

A page is never longer than 5 million bytes, and a page that takes more than 10 seconds to work through is given up.

## When a page is not taken

A page that the site lists and that gives no document is no failure of the reading. The result of the reading counts it: *… not taken* for a page with nothing to keep, and *… could not be read*, with the reason of one of them, for a page that failed. The page of the source lists each under **… documents not taken**, with the reason. The reason begins with one of five words:

| Begins with | Reasons this plugin gives | What happens |
|---|---|---|
| **Nothing to keep** | "… has no text that can be read without running its scripts"; "… has hardly any words"; "… only leads to other pages"; "… is of the type …" | If the page was read before, its earlier text stays. It is asked for again when its date in the sitemap changes, and after 30 days at the latest. A page that the sitemap gives no date for is asked for again after an hour, then after two, four and so on, up to 30 days |
| **Nothing there any more** | "… asks not to be indexed" | A page that was read before counts as deleted at the source: what happens then is your choice for **When deleted** |
| **Not there** | "… is not there" | The site answered 404 or 410. A page that was read before counts as deleted in the same way |
| **Could not be read** | "… answered 403"; "… is too large"; "… takes more than 10 seconds to read"; "… cannot be read as a page: it has more than 200000 parts"; "… is not below …. If that is the site you mean, attach that address"; "… leads to another server, …" | By the sitemap. It is tried again later, after an hour at first and then ever more rarely, up to a day |
| **In doubt** | "… leads to … for now", and whatever went wrong with a page while links were followed | Nothing is taken for deleted. The page is looked at again with every reading |

What each means for you:

- **No text without scripts.** The page fills itself in the browser. This plugin runs no scripts, so such a site cannot be read.
- **Hardly any words.** The text is shorter than `least_letters`. Lower the setting for this source if short pages matter.
- **Only leads to other pages.** Most of its words are links, or it is a list of teasers. The pages it leads to are read.
- **Asks not to be indexed.** The page, or its server, says `noindex` to robots. That is the site's wish and there is nothing to set.

**Read them again**, above the list, reads the source at once and asks for them again, but for those that were not there or had nothing any more. After an update that brings another version of the plugin, each source asks once more for what it could not take before, one request for each such page.

## When the site is unavailable

Some answers end the whole reading. What was stored until then stays, and nothing is taken for deleted. The reading is shown as failed, with one of these reasons:

| Reason | What it means | What to do |
|---|---|---|
| "… asks for more than 60 seconds between requests. That is too slow to read it" | The site's `robots.txt` asks for a longer wait than this plugin accepts | Nothing; the site cannot be read |
| "The robots.txt of … has more than 1000 rules. That is too many to obey" | | Nothing; the site cannot be read |
| "… answered that it is asked too often" | The site answered 429 | Raise `pause_seconds` for this source, and read it less often |
| "… could not be read: …" | The server did not answer, or answered with an error of its own, three times in a row, or once for `robots.txt`, for a sitemap or for the starting page | Wait; the next reading tries again |
| "… leads to another server, …. If that is the site you mean, attach that address" | The site lives at another name, such as with `www.` | Change the starting address to that one |
| "… is not on the public internet" | The name leads to a computer in a private network | See `allow_intranet` in the core's settings |
| "The source did not say within 60 minutes what it has" | Finding the pages took longer than `reading_minutes` | Lower `most_pages`, or raise `reading_minutes` for this source |

A site without `robots.txt`, or one that refuses it with a code from 400 to 499 other than 429, is read as if it allowed everything.

After a failure the source is tried again at its next time, and never sooner than 6 hours later. When it failed more than once in a row, the Sources page says "… could not be read N times in a row", and after each failure the pause is twice as long, up to a day, or up to the source's own time where that is longer. **Read now** tries at once.

## Pages that are removed from the site

A page that was read and is gone counts as deleted at the source, and **When deleted** decides: *keep* marks it as gone from this source, *forget* takes it out of the memory.

Removed pages are noticed only when one reading saw the whole site. They are not noticed when:

- the sitemap names more pages than `most_pages`, or a sitemap could not be read to its end;
- links were followed and some pages are further away than `depth`, or a page has more than 2,000 links, or the time for following links ran out, or a page could not be read that may lead to others.

In these cases a page is still taken for gone when a link leads to it and the site answers that it is not there.

## Removing the source, leaving the plugin out

**Remove the source** is at the bottom of **Change**. The page says: "Its documents stay in the collection. Those that still wait, and that no other source has, are given up." The pages stay searchable and are not read again.

**Leaving the plugin out** (`HTMSEEK_PLUGINS=plugins:-web`) needs a restart of the web server and of the jobs. Then:

- the Sources page and the Plugins page say at the top: "htmseek-web is installed and not loaded: HTMSEEK_PLUGINS leaves it out (-web). Its sources are not read.";
- the Plugins page also names the sources: "The plugin of web sources is not installed: … is not read.";
- a website in the list of sources has the kind `web`, its next reading reads "plugin not installed", and **Read now** cannot be pressed;
- the documents that were read stay in the collection;
- the kind **Website**, the section `web` of the settings, and the lists **Site** and **Authors** are not offered.

The core's manual says that its sources are not read until the plugin is loaded again (the page *Plugins*). Loading it again brings all of this back; the sources are read at their next time.

## What is not built

- **No scripts are run.** A page that only fills when its scripts run gives nothing.
- **No login.** No password, cookie or key can be given for a site.
- **No `http://`, no port, no proxy.**
- **One server for one source.** Other servers of the same site need sources of their own.
- **No files.** PDFs and other files that a site links to are not read.
- **No pictures, and no link targets in the text.** A link keeps its words only.
- **No rule for which pages to take.** There is the starting address, `depth` and `robots.txt`; nothing lets you name parts of a site to leave out or to take.
- **Pages beyond `most_pages` by a sitemap are never reached.** The same newest pages are looked at each time. Raise the setting, up to 5000.
- **By the links, nothing spares the site.** Every page is asked for whole at every reading.
- **Hidden text is found only where a page hides it plainly.**
- **The Settings page names the settings by their keys**, not by the titles that the form of a source shows.
