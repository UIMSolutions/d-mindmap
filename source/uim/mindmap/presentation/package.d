/// Presentation layer: driving adapters (HTTP/REST, web pages, CLI, desktop WebView).
module uim.mindmap.presentation;

public import uim.mindmap.presentation.cli;
public import uim.mindmap.presentation.http;
public import uim.mindmap.presentation.i18n;
public import uim.mindmap.presentation.rest;
public import uim.mindmap.presentation.web;
version (MindmapDesktop) public import uim.mindmap.presentation.webview;
