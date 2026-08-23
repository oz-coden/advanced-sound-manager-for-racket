# Advanced Sound Manager for Racket

> [!CAUTION]
> This is ONLY for Windows CURRENTLY.  
> macOS & Linux contributions / PRs are always welcome!

Japanese section is [available](#目次) in below this section.

## Table of Contents

1. [Summary](#summary)
2. [Background of Development](#background-of-development)
3. [Features](#features)
4. [Usage](#usage)
5. [Installation](#installation)
6. [LICENSE](#license)

## Summary

Advanced Sound Manager for Racket is a custom sound playback library.  
It extends the basic sound playback capabilities of Racket on Windows, adding essential features like stopping audio, seamless looping, and safe resource disposal to prevent background zombie processes.  

## Background of Development  

This project started during game development with Racket in the summer of 2025.  
I realized that the default sound playback function was inconvenient because once a sound started playing, it couldn't be stopped.  
To solve this, I traced back the original definitions, analyzed the underlying structure, and rewrote the implementation from scratch to gain full control over the audio.  

## Features

1. Play and Stop Audio at ANY TIME
2. Seamless Looping Support

## Usage  

Here is a basic example of how to use the sound manager:

```racket
#lang racket

(require "sound-manager.rkt")

;; Create a sound manager instance
;; (make-sound-manager path async? loop?)
(define my-bgm (make-sound-manager "bgm.mp3" #t #t))

;; Play the sound
(play-sound-manager my-bgm)

;; Change loop setting while playing
(loop-sound-manager my-bgm #f)

;; Stop the sound
(stop-sound-manager my-bgm)
```

## Installation

Download `sound-manager.rkt` and `sound-win.rkt` from this repository and place them in the same folder, and add them to your project directory.  
Then, just require it in your script:
`(require "sound-manager.rkt")`

## LICENSE

This project is released under the MIT License.

---

# Advanced Sound Manager for Racket

> [!CAUTION]
> 現在はWindowsでしか使用できません。   
> macOS / Linux 向けの対応コード（PR）の投稿を歓迎しています。お気軽にどうぞ！

## 目次

1. [概要](#概要)
2. [開発背景](#開発背景)
3. [機能](#機能)
4. [使い方](#使い方)
5. [導入方法](#導入方法)
6. [ライセンス](#ライセンス)

## 概要

Racket用の拡張サウンドマネージャーです。これは、Windows 上の Racket の基本的なサウンド再生機能を拡張し、標準機能では難しかった「音声の停止」「シームレスなループ再生」を実現しています。

## 開発背景

2025年の夏頃、Racketを使ってゲーム開発を行っていた際に、標準の音声再生機能では「一度再生した音を途中で止められない」という不便なところからこのプロジェクトを始めました。  
この問題を解決するため、元の定義を遡って調査し、その内部構造を分析した上で、オーディオをより高度に完全に制御できるよう、実装を書き直すことにしました。

## 機能

1. 任意のタイミングでの音楽の再生と停止
2. シームレスなループ再生

## 使い方

以下は基本的な使い方のサンプルです。

```racket
#lang racket

(require "sound-manager.rkt")

;; サウンドマネージャーのインスタンスを生成
;; (make-sound-manager ファイルパス 非同期再生か ループするか)
(define my-bgm (make-sound-manager "bgm.mp3" #t #t))

;; 音声を再生
(play-sound-manager my-bgm)

;; 再生中にループ設定を切り替える
(loop-sound-manager my-bgm #f)

;; 音声を停止
(stop-sound-manager my-bgm)

```

## 導入方法

本リポジトリから `sound-manager.rkt` と `sound-win.rkt` をダウンロードし、これらを同じフォルダに配置し、プロジェクトフォルダに配置してください。  
あとはスクリプト内で `(require "sound-manager.rkt")` と記述するだけで使用できます。

## ライセンス

This project is released under the MIT License.
