;; longest.clj: Clojure, a Lisp on the Java virtual machine. The namespace is compiled ahead of
;; time to class files, then to DEX. The run-time library of Clojure goes with it.
(ns longest)

;; [snippet:clojure]
(defn steps
  "The number of steps from n to 1. The hints ^long avoid boxed numbers."
  ^long [^long n]
  (loop [n n, count 0]
    (if (== n 1)
      count
      (recur (if (even? n) (quot n 2) (inc (* 3 n))) (inc count)))))

(defn longest
  "start * 1000 + steps for the longest chain that starts below limit."
  [limit]
  (loop [start 1, best 0, most 0]
    (if (>= start (long limit))
      (+ (* best 1000) most)
      (let [count (steps start)]
        (if (> count most)
          (recur (inc start) start count)
          (recur (inc start) best most))))))
;; [/snippet]
