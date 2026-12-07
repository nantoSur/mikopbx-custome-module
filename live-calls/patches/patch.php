<?php
/**
 * Patch MikoPBX files for the Live Calls module.
 *
 * Usage (inside the MikoPBX container):
 *   php patch.php /path/to/Elements.php /path/to/en/Common.php
 *
 * - Adds the LiveCallsController import and menu entry to Elements.php.
 * - Adds mm_LiveCalls / BreadcrumbLiveCalls translations.
 * The script is idempotent: running it twice does not duplicate anything.
 */

$elementsPath = $argv[1] ?? '';
$commonPath = $argv[2] ?? '';

if ($elementsPath === '' || $commonPath === '') {
    fwrite(STDERR, "Usage: php patch.php <Elements.php> <en/Common.php>\n");
    exit(1);
}

foreach ([$elementsPath, $commonPath] as $file) {
    if (!is_file($file) || !is_readable($file)) {
        fwrite(STDERR, "File not found or not readable: {$file}\n");
        exit(1);
    }
}

$changed = 0;

// ---------------------------------------------------------------------------
// Elements.php
// ---------------------------------------------------------------------------
$elements = file_get_contents($elementsPath);
if ($elements === false) {
    fwrite(STDERR, "Cannot read {$elementsPath}\n");
    exit(1);
}

if (strpos($elements, 'LiveCallsController') === false) {
    $importAnchor = "use MikoPBX\\AdminCabinet\\Controllers\\IvrMenuController;\n";
    $importLine = "use MikoPBX\\AdminCabinet\\Controllers\\LiveCallsController;\n";
    $count = 0;
    $elements = str_replace($importAnchor, $importAnchor . $importLine, $elements, $count);
    if ($count === 0) {
        fwrite(STDERR, "Import anchor not found in Elements.php\n");
        exit(1);
    }

    $menuAnchor = "                    CallDetailRecordsController::class => [\n"
        . "                        'caption' => 'mm_CallDetailRecords',\n"
        . "                        'iconclass' => 'list ul',\n"
        . "                        'action' => 'index',\n"
        . "                        'param' => '#reset-cache',\n"
        . "                        'style' => '',\n"
        . "                    ],\n";

    $menuBlock = "                    LiveCallsController::class => [\n"
        . "                        'caption' => 'mm_LiveCalls',\n"
        . "                        'iconclass' => 'phone volume',\n"
        . "                        'action' => 'index',\n"
        . "                        'param' => '',\n"
        . "                        'style' => '',\n"
        . "                    ],\n";

    $count = 0;
    $elements = str_replace($menuAnchor, $menuAnchor . $menuBlock, $elements, $count);
    if ($count === 0) {
        fwrite(STDERR, "CallDetailRecords menu anchor not found in Elements.php\n");
        exit(1);
    }

    if (file_put_contents($elementsPath, $elements) === false) {
        fwrite(STDERR, "Cannot write {$elementsPath}\n");
        exit(1);
    }
    $changed++;
    echo "Patched: {$elementsPath}\n";
} else {
    echo "Already patched: {$elementsPath}\n";
}

// ---------------------------------------------------------------------------
// en/Common.php
// ---------------------------------------------------------------------------
$common = file_get_contents($commonPath);
if ($common === false) {
    fwrite(STDERR, "Cannot read {$commonPath}\n");
    exit(1);
}

if (strpos($common, "'mm_LiveCalls'") === false) {
    $anchor = "    'mm_CallQueues' => 'Call queues',\n";
    $line = "    'mm_LiveCalls' => 'Live calls',\n";
    $count = 0;
    $common = str_replace($anchor, $anchor . $line, $common, $count);
    if ($count === 0) {
        fwrite(STDERR, "mm_CallQueues translation anchor not found\n");
        exit(1);
    }
    $commonChanged = true;
}

if (strpos($common, "'BreadcrumbLiveCalls'") === false) {
    $anchor = "    'BreadcrumbCallQueuesmodify' => 'Queue setup',\n";
    $line = "    'BreadcrumbLiveCalls' => 'Live calls',\n";
    $count = 0;
    $common = str_replace($anchor, $anchor . $line, $common, $count);
    if ($count === 0) {
        fwrite(STDERR, "Breadcrumb translation anchor not found\n");
        exit(1);
    }
    $commonChanged = true;
}

if (!empty($commonChanged)) {
    if (file_put_contents($commonPath, $common) === false) {
        fwrite(STDERR, "Cannot write {$commonPath}\n");
        exit(1);
    }
    echo "Patched: {$commonPath}\n";
} else {
    echo "Already patched: {$commonPath}\n";
}

exit(0);
